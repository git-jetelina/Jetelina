"""
module: JRouter

Author: Ono keiji

Description:
	define route urls and HTTP request/response middleware for Jetelina

functions
	_extract_sid(req)          extract session ID from Cookie header
	_mime_type(filepath)       determine Content-Type from file extension
	_serve_static(relpath)     serve static files under public/
	_format_response(res, sid) format HTTP.Response with JSON and Set-Cookie
	_wrap_get(handler)         wrap GET controller with session binding
	_wrap_post(handler)        wrap POST controller with JSON parsing and session binding
	_wrap_multipart(handler)   wrap multipart/form-data POST endpoint
	register_routes!()         register all route URLs to ROUTER
	_dev_hot_reload!()         synchronize modified code, config, and dictionary in DEV mode
"""
module JRouter

using HTTP, JSON3
using Jetelina.JFiles, Jetelina.JLog, Jetelina.JSession, Jetelina.JMessage, Jetelina.ConfigManager
using Jetelina.PostDataController, Jetelina.GetDataController, Jetelina.FileUploadController

JMessage.showModuleInCompiling(@__MODULE__)

export ROUTER, register_routes!

const ROUTER = HTTP.Router()
const PUBLIC_DIR = normpath(joinpath(JFiles.PROJECT_ROOT, "public"))

"""
function _extract_sid(req::HTTP.Request)

    Extract 'jetelina_sid' from the HTTP Cookie header.

# Arguments
- `req::HTTP.Request`: incoming HTTP request
- return: session ID string or nothing
"""
function _extract_sid(req::HTTP.Request)::Union{String, Nothing}
    cookie_header = HTTP.header(req, "Cookie", "")
    m = match(r"jetelina_sid=([a-zA-Z0-9\-]+)", cookie_header)
    return isnothing(m) ? nothing : String(m.captures[1])
end

"""
function _mime_type(filepath::String)

    Determine Content-Type header from file extension for static assets.

# Arguments
- `filepath::String`: target static file path
- return: MIME type string
"""
function _mime_type(filepath::String)::String
    ext = lowercase(splitext(filepath)[2])
    ext == ".html"  && return "text/html; charset=utf-8"
    ext == ".js"    && return "application/javascript; charset=utf-8"
    ext == ".css"   && return "text/css; charset=utf-8"
    ext == ".json"  && return "application/json; charset=utf-8"
    ext == ".png"   && return "image/png"
    ext == ".jpg"   && return "image/jpeg"
    ext == ".jpeg"  && return "image/jpeg"
    ext == ".gif"   && return "image/gif"
    ext == ".svg"   && return "image/svg+xml"
    ext == ".ico"   && return "image/x-icon"
    ext == ".woff"  && return "font/woff"
    ext == ".woff2" && return "font/woff2"
    ext == ".ttf"   && return "font/ttf"
    return "application/octet-stream"
end

"""
function _serve_static(relpath::AbstractString)

    Serve a static file under public/ with path-traversal protection.

# Arguments
- `relpath::AbstractString`: relative path requested under public/
- return: HTTP.Response containing file bytes or 404 page
"""
function _serve_static(relpath::AbstractString)::HTTP.Response
    clean_rel = lstrip(relpath, '/')
    fullpath = normpath(joinpath(PUBLIC_DIR, clean_rel))

    # Prevent directory traversal outside PUBLIC_DIR
    if !startswith(fullpath, PUBLIC_DIR) || !isfile(fullpath)
        err404 = joinpath(PUBLIC_DIR, "error-404.html")
        body = isfile(err404) ? Base.read(err404) : "404 Not Found"
        return HTTP.Response(404, ["Content-Type" => "text/html; charset=utf-8"], body)
    end

    return HTTP.Response(200, ["Content-Type" => _mime_type(fullpath)], Base.read(fullpath))
end

"""
function _format_response(res, sid::Union{String, Nothing})

    Build HTTP.Response with JSON payload and optional Set-Cookie header.

# Arguments
- `res`: controller return value (Dict, String, Bool, or nothing)
- `sid::Union{String, Nothing}`: current request session ID
- return: formatted HTTP.Response
"""
function _format_response(res, sid::Union{String, Nothing})::HTTP.Response
    headers = ["Content-Type" => "application/json; charset=utf-8"]

    # Attach Set-Cookie if a new session was generated during this request (e.g., login or initialDb)
    new_sid = Base.get(task_local_storage(), :new_sid, nothing)
    if !isnothing(new_sid)
        push!(headers, "Set-Cookie" => "jetelina_sid=$(new_sid); Path=/; HttpOnly; SameSite=Lax")
    elseif !isnothing(sid) && isnothing(JSession.get())
        # Clear cookie if session was invalidated (e.g., logout)
        push!(headers, "Set-Cookie" => "jetelina_sid=; Path=/; Max-Age=0; HttpOnly; SameSite=Lax")
    end

    if isnothing(res)
        return HTTP.Response(401, headers, JSON3.write(Dict("result" => false, "errmsg" => "Unauthorized")))
    elseif res isa String
        return HTTP.Response(200, headers, res)
    else
        return HTTP.Response(200, headers, JSON3.write(res))
    end
end

"""
function _wrap_get(handler::Function)

    Wrap a GET controller function with TaskLocalStorage session binding.

# Arguments
- `handler::Function`: zero-argument GET controller function
- return: HTTP.Request handler function
"""
# 起動時に古いクロージャが固定されるのを防ぎ、常に最新の関数を呼び出す
function _wrap_get(handler::Function)
    return function (req::HTTP.Request)
        _dev_hot_reload!()
        sid = _extract_sid(req)
        JSession.attach_session!(sid)
        task_local_storage(:new_sid, nothing)
        try
            # invokelatest を使うことで Revise で更新された最新の定義を確実に実行する
            res = Base.invokelatest(handler)
            return _format_response(res, sid)
        catch e
#            Base.showerror(stderr, e, catch_backtrace())
#            println(stderr)
            errnum = JLog.getLogHash()
            trace = sprint(showerror, e, catch_backtrace())
            JLog.writetoLogfile("[errnum:$errnum] JRouter GET error ($(req.target)): $trace")
            return HTTP.Response(500, ["Content-Type" => "application/json"], JSON3.write(Dict("result" => false, "errmsg" => string(e))))
        end
    end
end

"""
function _wrap_post(handler::Function)

    Wrap a POST controller function with JSON body parsing and session binding.

# Arguments
- `handler::Function`: single-argument POST controller function accepting payload::Dict
- return: HTTP.Request handler function
"""
function _wrap_post(handler::Function)
    return function (req::HTTP.Request)
        _dev_hot_reload!()
        sid = _extract_sid(req)
        JSession.attach_session!(sid)
        task_local_storage(:new_sid, nothing)
        try
            body_str = String(req.body)
            payload = isempty(body_str) ? Dict{String, Any}() : JSON3.read(body_str, Dict{String, Any})

            # Pass parsed payload Dict explicitly to controller
            #res = handler(payload)
            res = Base.invokelatest(handler, payload)
            return _format_response(res, sid)
        catch e
#           Base.showerror(stderr, e, catch_backtrace())
#            println(stderr)
            errnum = JLog.getLogHash()
            trace = sprint(showerror, e, catch_backtrace())
            JLog.writetoLogfile("[errnum:$errnum] JRouter POST error ($(req.target)): $trace")
#            JLog.writetoLogfile("[errnum:$errnum] JRouter POST error ($(req.target)): $e")
            return HTTP.Response(500, ["Content-Type" => "application/json"], JSON3.write(Dict("result" => false, "errmsg" => string(e))))
        end
    end
end

"""
function _wrap_multipart(handler::Function)

    Wrap a multipart/form-data POST endpoint (e.g., CSV file upload).

# Arguments
- `handler::Function`: single-argument controller function accepting req::HTTP.Request
- return: HTTP.Request handler function
"""
function _wrap_multipart(handler::Function)
    return function (req::HTTP.Request)
        _dev_hot_reload!()
        sid = _extract_sid(req)
        JSession.attach_session!(sid)
        task_local_storage(:new_sid, nothing)
        try
#            res = handler(req)
            res = Base.invokelatest(handler, payload)
            return _format_response(res, sid)
        catch e
            errnum = JLog.getLogHash()
            JLog.writetoLogfile("[errnum:$errnum] JRouter Multipart error ($(req.target)): $e")
            return HTTP.Response(500, ["Content-Type" => "application/json"], JSON3.write(Dict("result" => false, "errmsg" => string(e))))
        end
    end
end

"""
function register_routes!()

    Register all HTML, API, and static asset routes to ROUTER.
"""
function register_routes!()
    #===
      HTML Pages
    ===#
    # Jetelina dashboard page
    HTTP.register!(ROUTER, "GET", "/", req -> _serve_static("jetelina/jetelina_dashboard.html"))
    HTTP.register!(ROUTER, "GET", "/jetelina", req -> _serve_static("jetelina/jetelina_dashboard.html"))
    HTTP.register!(ROUTER, "GET", "/jetelina/", req -> _serve_static("jetelina/jetelina_dashboard.html"))

    #===
      Jetelina initialize
    ===#
    HTTP.register!(ROUTER, "POST", "/initialdb", _wrap_post(PostDataController.initialDb))
    HTTP.register!(ROUTER, "POST", "/initialuser", _wrap_post(PostDataController.initialUser))

    #===
      Authentication
        handle user account management
    ===#
    HTTP.register!(ROUTER, "POST", "/chkaccount", _wrap_post(PostDataController.login))
    HTTP.register!(ROUTER, "GET",  "/goodbyenow", _wrap_get(GetDataController.logout))
    # HTTP.register!(ROUTER, "POST", "/getuserinfo", _wrap_post(PostDataController.getUserInfoKeys))
    HTTP.register!(ROUTER, "POST", "/userregist", _wrap_post(PostDataController.userRegist))
    # HTTP.register!(ROUTER, "POST", "/refuserattribute", _wrap_post(PostDataController.refUserAttribute))
    # HTTP.register!(ROUTER, "POST", "/refuserinfo", _wrap_post(PostDataController.refUserInfo))
    # HTTP.register!(ROUTER, "POST", "/updateuserinfo", _wrap_post(PostDataController.updateUserInfo))
    # HTTP.register!(ROUTER, "POST", "/updateuserdata", _wrap_post(PostDataController.updateUserData))
    # HTTP.register!(ROUTER, "POST", "/updateuserlogindata", _wrap_post(PostDataController.updateUserLoginData))
    HTTP.register!(ROUTER, "POST", "/deleteuser", _wrap_post(PostDataController.deleteUserAccount))

    #===
      Teach how to talk to Jetelina, very private feature
        may will be commented
    ===#
    HTTP.register!(ROUTER, "POST", "/jetelinawords", _wrap_post(PostDataController._addJetelinaWords))

    #===
      Function panel features
        urls for using in function panel.
        handle csv file upload, manipulate db, apis and so on
    ===#
    # Handle DB tables
    # returns DBs working availability
    HTTP.register!(ROUTER, "GET",  "/getdbsavailability", _wrap_get(GetDataController.getWorkingDBList))
    # returns table list data in Json
    HTTP.register!(ROUTER, "GET",  "/getalldbtable", _wrap_get(GetDataController.getTableList))
    # return migration-able table list
    HTTP.register!(ROUTER, "GET",  "/getmigrationtablelist", _wrap_get(GetDataController.mig_getTableList))
    # drops table by ordering
    HTTP.register!(ROUTER, "POST", "/deletetable", _wrap_post(PostDataController.deleteTable))
    # returns column list ordered by table in Json
    HTTP.register!(ROUTER, "POST", "/getcolumns", _wrap_post(PostDataController.getColumns))
    # execute table migration
    HTTP.register!(ROUTER, "POST", "/executedbmigration", _wrap_post(PostDataController.execTableMigration))
    # revert table migration
    HTTP.register!(ROUTER, "POST", "/canceldbmigration", _wrap_post(PostDataController.revertTableMigration))

    # Handle json data for db action of insert/update/delete/select
    # can use whichever url, the backs are same. :)
    HTTP.register!(ROUTER, "POST", "/apiactions", _wrap_post(PostDataController.handleApipostdata))
    HTTP.register!(ROUTER, "POST", "/plzjetelina", _wrap_post(PostDataController.handleApipostdata))
    HTTP.register!(ROUTER, "POST", "/executionapi", _wrap_post(PostDataController.handleApipostdata))
    # switching user handle database
    HTTP.register!(ROUTER, "POST", "/switchdb", _wrap_post(PostDataController.switchDB))
    # database connection check
    HTTP.register!(ROUTER, "POST", "/ispath", _wrap_post(PostDataController.prepareDbEnvironment))

    # Handle APIs
    # create api from posting data of db table columns
    HTTP.register!(ROUTER, "POST", "/createapi", _wrap_post(PostDataController.createApi))
    # api test before doing createapi
    # indeed '/createapi' and 'testapi' are same, but wanna indicate them difference url
    HTTP.register!(ROUTER, "POST", "/testapi", _wrap_post(PostDataController.createApi))
    # returns API(SQL) list in Json
    HTTP.register!(ROUTER, "GET",  "/getapilist", _wrap_get(GetDataController.getApiList))
    # delete api from JC["sqllistfile"] file
    HTTP.register!(ROUTER, "POST", "/deleteapi", _wrap_post(PostDataController.deleteApi))
    # get the relational list
    HTTP.register!(ROUTER, "POST", "/getrelatedlist", _wrap_post(PostDataController.getRelatedTableApi))
    # search error log
    HTTP.register!(ROUTER, "POST", "/searcherror", _wrap_post(PostDataController.searchErrorLog))

    # Handle CSV file
    # csv file upload and insert to DB
    HTTP.register!(ROUTER, "POST", "/postcsvfile", _wrap_multipart(FileUploadController.fup))
    # reads uploaded csv file, but does not be used now, really?
    HTTP.register!(ROUTER, "GET",  "/getcsvdata", _wrap_get(FileUploadController.read))

    #===
      Stats features
        urls for using in stats functions.
        handle analyzed data to draw 2D and/or 3D graphic, and gives suggestion
    ===#
    # gets 'table combination vs access' relation data in stats panel
    HTTP.register!(ROUTER, "GET",  "/gettablecombivsaccessrelationdata", _wrap_get(GetDataController.getTableCombiVsAccessRelationData))
    # gets sql performance data in stats panel
    HTTP.register!(ROUTER, "GET",  "/getapiaccessdata", _wrap_get(GetDataController.getApiAccessData))
    HTTP.register!(ROUTER, "GET",  "/getdbaccessdata", _wrap_get(GetDataController.getDBAccessData))
    HTTP.register!(ROUTER, "GET",  "/getperformancedata_real", _wrap_get(GetDataController.getPerformanceRealData))
    HTTP.register!(ROUTER, "GET",  "/getperformancedata_test", _wrap_get(GetDataController.getPerformanceTestData))
    HTTP.register!(ROUTER, "GET",  "/chkexistimprapifile", _wrap_get(GetDataController.checkExistImproveApiFile))
    HTTP.register!(ROUTER, "GET",  "/getsuggestiondata", _wrap_get(GetDataController.getSuggestionData))

    HTTP.register!(ROUTER, "POST", "/getapiexecspeed", _wrap_post(PostDataController.getApiExecutionSpeed))

    #===
      Configuration features
        urls for using in updating or something in Configuration parameters.
    ===#
    HTTP.register!(ROUTER, "POST", "/getconfigdata", _wrap_post(PostDataController.getConfigData))
    HTTP.register!(ROUTER, "POST", "/changeconfigdata", _wrap_post(PostDataController.configParamUpdate))
    HTTP.register!(ROUTER, "GET",  "/getconfigchangehistory", _wrap_get(GetDataController.getConfigHistory))
    HTTP.register!(ROUTER, "GET",  "/getoperationhistory", _wrap_get(GetDataController.getOperationHistory))

    #===
      AI chat features
        through chatting strings with an user, get a correct command name
    ===#
    HTTP.register!(ROUTER, "POST", "/aichat", _wrap_post(PostDataController.getAiChatCommand))

    #===
      Static assets fallback (CSS, JS, images, fonts under public/)
    ===#
    HTTP.register!(ROUTER, "GET", "/**", req -> _serve_static(HTTP.URI(req.target).path))
end
const _DEV_MTIMES = Dict{String, Float64}()

"""
function _dev_hot_reload!()

    In DEV mode (when Revise is loaded), synchronize modified Julia files,
    reload JetelinaConfig.cnf via ConfigManager._readConfig(), and regenerate
    scenario.js via ConfigManager.createScenario() when base.jdic changes.
"""
function _dev_hot_reload!()
    isdefined(Main, :Revise) || return

    # 1. Reload modified Julia source files (*.jl)
    Main.Revise.revise()

    # 2. Reload config/JetelinaConfig.cnf if modified
    cfg_path = joinpath(JFiles.PROJECT_ROOT, "config", "JetelinaConfig.cnf")
    if isfile(cfg_path)
        mt = mtime(cfg_path)
        if Base.get(_DEV_MTIMES, cfg_path, 0.0) != mt
            _DEV_MTIMES[cfg_path] = mt
            Base.invokelatest(ConfigManager._readConfig)
        end
    end

    # 3. Regenerate public/jetelina/js/scenario.js if data/models/base.jdic is modified
    dic_path = joinpath(JFiles.PROJECT_ROOT, "data", "models", "base.jdic")
    if isfile(dic_path)
        mt = mtime(dic_path)
        if Base.get(_DEV_MTIMES, dic_path, 0.0) != mt
            _DEV_MTIMES[dic_path] = mt
            Base.invokelatest(ConfigManager.createScenario)
        end
    end
end

end # module JRouter
