"""
module: PostDataController

Author: Ono keiji

Description:
	all controll for poting data from clients

functions
	initialDb(payload::Dict) the first database setting to Jetelina. this is the initialize of all. once in a life.
	initialUser(payload::Dict) register the first users into jetelina_user_table. once in a life.
	getConfigData(payload::Dict) get a configuration parameter data ordered by posting data.
	handleApipostdata(payload::Dict) execute ordered API by posting data.
	createApi(payload::Dict) create API and SQL select sentence from posting data.
	getColumns(payload::Dict) get ordered tables's columns.
	deleteTable(payload::Dict) delete table by ordering.
	userRegist(payload::Dict) register a new user.
	login(payload::Dict) login procedure.
	getUserInfoKeys(payload::Dict) get "user_info" column key data.
	refUserAttribute(payload::Dict) refer the user attribute after login().
	refUserInfo(payload::Dict) refer the user_info.
	updateUserInfo(payload::Dict) update user information data.
	updateUserData(payload::Dict) update user data.
	updateUserLoginData(payload::Dict) update user login data like logincount,logindate,.....
	deleteUserAccount(payload::Dict) delete user account from jetelina_user_table.
	deleteApi(payload::Dict) delete api by ordering from JC["sqllistfile"] file, then refresh the DataFrame.
	configParamUpdate(payload::Dict) update configuration parameter.
	getRelatedTableApi(payload::Dict) get the list of relational with 'table' or 'api'.
	switchDB(payload::Dict) switching user handle database.
	searchErrorLog(payload::Dict) searching orderd log as 'errnum' in log file.
	prepareDbEnvironment(payload::Dict) database connection checking, and initializing database if needed.
	getApiExecutionSpeed(payload::Dict) get api execution speed data.
	getAiChatCommand(payload::Dict) get AI chat command ID and score.
	execTableMigration(payload::Dict) execute migration not-Jetelina table to Jetelina table.
	revertTableMigration(payload::Dict) revert migration Jetelina table to not-Jetelina table.
"""
module PostDataController

using DataFrames, CSV
using Jetelina.JFiles, Jetelina.JLog, Jetelina.ApiSqlListManager, Jetelina.DBDataController, Jetelina.JMessage, Jetelina.JSession, Jetelina.JAiE5ChatController
import Jetelina.ConfigManager as j_config

JMessage.showModuleInCompiling(@__MODULE__)

export initialDb, initialUser, getConfigData, handleApipostdata, createApi, getColumns, deleteTable, userRegist, login, getUserInfoKeys, refUserAttribute, refUserInfo, updateUserInfo,
    updateUserData, updateUserLoginData, deleteUserAccount, deleteApi, configParamUpdate, searchErrorLog, prepareDbEnvironment, getApiExecutionSpeed, getRelatedTableApi, switchDB, getAiChatCommand, execTableMigration, revertTableMigration

"""
	function initialDb(payload::Dict)
		
		the first database setting to Jetelina. this is the initialize of all. once in a life.

# Arguments
- payload::Dict: passed http data
"""
function initialDb(payload::Dict)
    db::String = payload["jetelinadb"]
    mode::String = "init"
    param = payload
    flg::Bool = false

    #===
    		Attention:
    			this session data is mandatory, because in _comfingParam.. and registering user process
    			require this session data.
    			indeed this 'myself' is registerd in the table at the same time of creating user table,
    			and is deleted at the end of this initial process by calling deleteUser() in initialprocess.js.

    			the secound param '0' is dummy. but it expectables in Postgres, but not Mysql, whichever the following
    			process use the first param 'myself', do not worry. :) 
    	===#
    JSession.set("myself", 1)

    ret = _configParamUpdate(param)
    if DBDataController.prepareDbEnvironment(db, mode)[1]
        flg = true
    end

    return Dict("result" => flg, "Jetelina" => "[{}]")
end
"""
	function initialUser(payload::Dict) 
		
		register the first users into jetelina_user_table. once in a life.

# Arguments
- payload::Dict: passed http data
"""
function initialUser(payload::Dict)
    ret = ""
    users = payload["users"]

    if !isnothing(users)
        for un in users
            ret = DBDataController.userRegist(un)
        end
    end

    return ret
end
"""
function getConfigData(payload::Dict)

	get a configuration parameter data ordered by posting data.

# Arguments
- payload::Dict: passed http data
- return: json data including ordered a configuration if there were. ex. {"result":true,"logfile":"log.txt"}
"""
function getConfigData(payload::Dict)
    d = payload["param"]

    if !isnothing(j_config.JC[d])
        return Dict("result" => true, d => j_config.JC[d])
    else
        return Dict("result" => false)
    end
end

"""
function handleApipostdata(payload::Dict)

	execute ordered API by posting data.

# Arguments
- payload::Dict: passed http data
- return: insert/update/delete -> true/false
		  select               -> json format data
		  error                -> false
"""
function handleApipostdata(payload::Dict)
    return DBDataController.executeApi(payload)
end
"""
function createApi(payload::Dict)

	create API and SQL select sentence from posting data.

# Arguments
- payload::Dict: passed http data
- return: this sql is already existing -> json {"resembled":true}
		  new sql then success to append it to  -> json {"apino":"<something no>"}
					   fail to append it to     -> false
"""
function createApi(payload::Dict)
    if !isnothing(JSession.get())
        mode = payload["mode"]
        #===
        			Tips:
        				expect mode is "" or "pre".
        				""->registration
        				"pre"->api test
        		===#
        if isnothing(mode) || length(mode) == 0
            mode = "ok"
        end

        return DBDataController.createApiSelectSentence(payload, mode)
    else
        return nothing
    end
end
"""
function getColumns(payload::Dict)

	get ordered tables's columns with json style.
	ordered table name is posted as the name 'tablename' in payload.

# Arguments
- payload::Dict: passed http data
"""
function getColumns(payload::Dict)
    if !isnothing(JSession.get())
        ret = ""
        tableName = payload["tablename"]
        if !isnothing(tableName)
            ret = DBDataController.getColumns(tableName)
        end

        return ret
    else
        return nothing
    end
end
"""
function deleteTable(payload::Dict)

	delete table by ordering. this function calls DBDataController.dropTable(tableName,stichwort), so 'delete' meaning is really 'drop'.
	ordered table name is posted as the name 'tablename' in payload.

# Arguments
- payload::Dict: passed http data
"""
function deleteTable(payload::Dict)
    if !isnothing(JSession.get())
        ret = ""
        tableName::Vector = payload["tablename"]
        stichwort::String = payload["pass"]
        if !isnothing(tableName)
            ret = DBDataController.dropTable(tableName, stichwort)
        end

        return ret
    else
        return nothing
    end
end
"""
function userRegist(payload::Dict)

	register a new user

# Arguments
- payload::Dict: passed http data
- return::boolean: success->true  fail->false        
"""
function userRegist(payload::Dict)
    if !isnothing(JSession.get())
        ret = ""
        username = payload["username"]
        if !isnothing(username)
            ret = DBDataController.userRegist(username)
        end

        return ret
    else
        return nothing
    end
end
"""
function login(payload::Dict)

	login procedure. just checking the existence here.
	user's login account is posted as the name 'username' in payload.

# Arguments
- payload::Dict: passed http data
"""
function login(payload::Dict)
    ret = ""
    userName = payload["username"]
    if !isnothing(userName)
        ret = DBDataController.chkUserExistence(userName)
    end

    # set session data
    if ret["result"]
        j = ret["Jetelina"]
        #===
        			Tips:
        				'j' is vector tuple data. the order is to reference chkUserExistence().
        				j[1][1] -> user id        
        				j[1][2] -> username
        				j[1][3] -> nickname
        				j[1][4] -> logincount
        				j[1][5] -> logindate
        				j[1][6] -> logoutdate
        				j[1][7] -> generation
        											so far
        		===#
        if !isnothing(j) && 0 < length(j)
            if !isnothing(j[1][2]) && !isnothing(j[1][1])
                JSession.set(j[1][2], j[1][1])
                #===
                					Tips:
                						set data base type that is used at the last login
                						register default dbtype in the config, if there were no data in user_info
                				===#
                u = DBDataController.refUserInfo(j[1][1], "last_dbtype", 1)
                if !ismissing(u[:, :last_dbtype][1])
                    JSession.setDBType(u[:, :last_dbtype][1])
                else
                    # go to register
                    DBDataController.updateUserInfo(j[1][1], "last_dbtype", j_config.JC["dbtype"])
                end
            end
        end
    end

    return ret
end
"""
function getUserInfoKeys(payload::Dict)

	get "user_info" column key data.

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function getUserInfoKeys(payload::Dict)
    ret = ""
    uid = payload["uid"]
    if !isnothing(uid)
        ret = DBDataController.getUserInfoKeys(uid)
    end

    return ret
end

"""
function refUserAttribute(payload::Dict)

	refer the user attribute after login().
	the user is not autherized here yet.

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function refUserAttribute(payload::Dict)
    ret = ""
    uid = payload["uid"]
    key = payload["key"]
    val = payload["val"]
    if !isnothing(uid) && !isnothing(key) && !isnothing(val)
        ret = DBDataController.refUserAttribute(uid, key, val)
    end

    return ret
end
"""
function updateUserInfo(payload::Dict)

	update user information data

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function updateUserInfo(payload::Dict)
    ret = ""
    uid = payload["uid"]
    key = payload["key"]
    val = payload["val"]
    if !isnothing(uid) && !isnothing(key) && !isnothing(val)
        ret = DBDataController.updateUserInfo(uid, key, val)
    end

    return ret
end
"""
function refUserInfo(payload::Dict)

	refer the user_info

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function refUserInfo(payload::Dict)
    ret = ""
    uid = payload["uid"]
    key = payload["key"]
    if !isnothing(uid) && !isnothing(key)
        rettype = 0 # expect json type
        ret = DBDataController.refUserInfo(uid, key, rettype)
    end

    return ret
end
"""
function updateUserData(payload::Dict)

	update user data
	this function can use for simple column form, I mean not for jsonb column.

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function updateUserData(payload::Dict)
    ret = ""
    uid = payload["uid"]
    key = payload["key"]
    val = payload["val"]
    if !isnothing(uid) && !isnothing(key) && !isnothing(val)
        ret = DBDataController.updateUserData(uid, key, val)
    end

    return ret
end
"""
function updateUserLoginData(payload::Dict)

	update user login data like logincount,logindate,.....

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function updateUserLoginData(payload::Dict)
    ret = ""
    uid = payload["uid"]
    if !isnothing(uid)
        ret = DBDataController.updateUserLoginData(uid)
    end

    return ret
end
"""
function deleteUserAccount(payload::Dict)

	delete user account from jetelina_user_table

# Arguments
- payload::Dict: passed http data
- return: true/false in json form
"""
function deleteUserAccount(payload::Dict)
    if !isnothing(JSession.get())
        ret = ""
        uid = payload["uid"]
        if !isnothing(uid)
            ret = DBDataController.deleteUserAccount(uid)
        end

        return ret
    else
        return nothing
    end
end
"""
function _addJetelinaWords(payload::Dict)

	expected keeping a private func.
	this should not open to all users.

# Arguments
- payload::Dict: passed http data
"""
function _addJetelinaWords(payload::Dict)
    newwords = payload["sayjetelina"]
    arr = payload["arr"]

    # adding scenario
    scenarioFile = JFiles.getJsFileNameFromPublicPath("scenario.js")
    scenarioTmpFile = JFiles.getJsFileNameFromPublicPath("scenario.tmp")
    target_scenario = "scenario[\"$arr\"]"
    rewritestring = ""

    open(scenarioTmpFile, "w") do tf
        open(scenarioFile, "r") do f
            #===
            				Tips:
            					reject a new line char by keep=false,
            					then do println()
            			===#
            for ss in eachline(f, keep=false)
                if startswith(ss, target_scenario)
                    # add the new word to there at here
                    ss = ss[1:length(ss)-2] * ",\"$newwords\"];"
                end

                println(tf, ss)
            end
        end
    end

    #after all, return the name of scenarioTmpFile to scenarioFile
    mv(scenarioTmpFile, scenarioFile, force=true)

    return true
end
"""
function deleteApi(payload::Dict)

	delete api by ordering from JC["sqllistfile"] file, then refresh the DataFrame.

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form	
"""
function deleteApi(payload::Dict)
    apis::Vector = payload["apino"]
    stichwort = payload["pass"]
    jmsg::String = string("compliment me!")
    retapis::String = join(apis, ",") # ["a","b"] -> "a,b" oh ＼(^o^)／
    ret = ""

    if DBDataController.refStichWort(stichwort)
        if (ApiSqlListManager.deleteApiFromList(apis))
            ret = Dict("result" => true, "apiname" => "$retapis", "message from Jetelina" => jmsg)
        else
            ret = Dict("result" => false, "apiname" => "$retapis", "errmsg" => "Oh my, failed the deleting. Type 'show error' to show somethin' if you're lucky.")
        end
    else
        ret = Dict("result" => false, "message from Jetelina" => "wrong pass phrase")
    end

    return ret
end
"""
function configParamUpdate(payload::Dict)

	update configuration parameter

# Arguments
- payload::Dict: passed http data
- return: ture/false in json form
"""
function configParamUpdate(payload::Dict)
    param = payload
    return _configParamUpdate(param)
end

function _configParamUpdate(param::Dict)
    ret = ""
    jmsg::String = string("compliment me!")
    #===
    		Tips:
    			as you know, 'jetelina' database should be created in mysql, not in postgresql, the reasons are ref each lib programs.
    			there is no chance to create 'jetelina' database until here if postgresql were initial.
    			thus, have to check the database existence and create it if there were no yet.
    			you may think it should be executed in other placce, e.g. ConfigManager, but could not do it because of some dificult 
    			technical reasons.(T_T)
    			someday, when Genie compiler will not need .autoload sequence.
    	===#
    if !isnothing(param)
        cpur::Bool = false
        key::String = ""
        value::String = ""

        if j_config.configParamUpdate(param)
            cpur = true
        end

        for (k, v) in param
            key = k
            value = v
            if k == "dbtype" && v == "mysql"
                DBDataController.createJetelinaDatabaseinMysql()
            end
        end


        ret = Dict("result" => cpur, "Jetelina" => "[{}]", "target" => key, "message from Jetelina" => jmsg)
    end

    return ret
end
"""
function getRelatedTableApi(payload::Dict)

	get the list of relational with 'table' or 'api'

# Arguments
- payload::Dict: passed http data
- return: json: contains the list data
"""
function getRelatedTableApi(payload::Dict)
    searchKey::String = ""
    target::String = ""
    table::String = payload["table"]
    api::String = payload["api"]
    jmsg::String = string("compliment me!")

    if 0 < length(table)
        searchKey = "table"
        target = table
    elseif 0 < length(api)
        searchKey = "api"
        target = api
    end

    ret = ApiSqlListManager.getRelatedList(searchKey, target)
    if (0 < length(ret))
        Dict("result" => true, "target" => target, "list" => ret, "message from Jetelina" => jmsg)
    else
        Dict("result" => false, "target" => target, "list" => 0, "errmsg" => "Oh my, there is no initial APIs, guess somethi' had happend at uploading file, ah..... sorry")
    end
end
"""
function switchDB(payload::Dict)

	switching user handle database

# Arguments
- payload::Dict: passed http data
"""
function switchDB(payload::Dict)
    db::String = payload["param"]
    jmsg::String = string("compliment me!")

    if (!isnothing(db) && db != "")
        JSession.setDBType(db)
        j_config.JC["dbtype"] = db
    end

    return Dict("result" => true, "message from Jetelina" => jmsg)
end
"""
function searchErrorLog(payload::Dict)

	searching orderd log as 'errnum' in log file

# Arguments
- payload::Dict: passed http data
- return::String  string in log file has 'errnum'
"""
function searchErrorLog(payload::Dict)
    errnum = payload["errnum"]
    err = JLog.searchinLogfile(errnum)
    return Dict("result" => true, "errlog" => "$err")
end
"""
function prepareDbEnvironment(payload::Dict)

	simply connection check

# Arguments
- payload::Dict: passed http data
- return::String  success -> true, fail -> false
"""
function prepareDbEnvironment(payload::Dict)
    db::String = payload["db"]
    mode::String = payload["mode"]
    available::Bool = false
    db_config::String = ""
    df::DataFrame = DataFrame()

    if db == "postgresql"
        available = j_config.JC["pg_work"]
        db_config = "pg_work"
        df = DataFrame(
            "pg_host" => j_config.JC["pg_host"],
            "pg_port" => j_config.JC["pg_port"],
            "pg_user" => j_config.JC["pg_user"],
            "pg_password" => j_config.JC["pg_password"],
            "pg_dbname" => j_config.JC["pg_dbname"],
            "pg_sslmode" => j_config.JC["pg_sslmode"],
        )
    elseif db == "mysql"
        available = j_config.JC["my_work"]
        db_config = "my_work"
        df = DataFrame(
            "my_host" => j_config.JC["my_host"],
            "my_port" => j_config.JC["my_port"],
            "my_user" => j_config.JC["my_user"],
            "my_password" => j_config.JC["my_password"],
            "my_dbname" => j_config.JC["my_dbname"],
            "my_unix_socket" => j_config.JC["my_unix_socket"],
        )
    elseif db == "redis"
        available = j_config.JC["redis_work"]
        db_config = "redis_work"
        df = DataFrame("redis_host" => j_config.JC["redis_host"], "redis_port" => j_config.JC["redis_port"], "redis_password" => j_config.JC["redis_password"], "redis_dbname" => j_config.JC["redis_dbname"])
    elseif db == "mongodb"
        available = j_config.JC["mongodb_work"]
        db_config = "mongodb_work"
        df = DataFrame(
            "mongodb_host" => j_config.JC["mongodb_host"],
            "mongodb_port" => j_config.JC["mongodb_port"],
            "mongodb_dbname" => j_config.JC["mongodb_dbname"],
            "mongodb_collection" => j_config.JC["mongodb_collection"],
            "mongodb_user" => j_config.JC["mongodb_user"],
            "mongodb_password" => j_config.JC["mongodb_password"],
        )
    end

    ret = DBDataController.prepareDbEnvironment(db, mode)
    if ret[1]
        if !available
            # change config parameter
            if j_config.configParamUpdate(Dict(db_config => "true"))
                return Dict("result" => true, "Jetelina" => "[{}]")
            else
                err = """Oh my, failed at updating configuration $db_config"""
                return Dict("result" => false, "Jetelina" => "[{}]", "errmsg" => "$err")
            end
        else
#            return Dict("result" => true, "Jetelina" => "[{}]")
        end
    else
        err = """Ooops, failed at checkin' the connection, may need to update the connection parameters. <start>type 'show parameter'<st>which ... -> type to point parameter like 'my_password'<st>type 'change parameter'<st>set your new data for updating<end>then try again. rely on me :)"""
        return Dict("result" => false, "Jetelina" => copy.(eachrow(df)), "preciousmsg" => "$err")
    end
end
"""
function getApiExecutionSpeed(payload::Dict)

	get api execution speed data.

# Arguments
- payload::Dict: passed http data
- return: json: contains the list data
"""
function getApiExecutionSpeed(payload::Dict)
    apino::String = payload["apino"]
    fname::String = joinpath(JFiles.getFileNameFromLogPath(j_config.JC["apiperformancedatapath"]), apino)
    maxrow::Int = j_config.JC["json_max_lines"]
    ret = ""

    if isfile(fname)
        df = CSV.read(fname, DataFrame, limit=maxrow)
        unique!(df, :date)
        linecount::Int = 0

        if (0 < nrow(df))
            ret = Dict("result" => true, "Jetelina" => copy.(eachrow(df)))
        else
            ret = Dict("result" => true, "Jetelina" => "[{}]", "target" => apino, "message from Jetelina" => "the data is not yet")
        end
    else
        ret = Dict("result" => true, "Jetelina" => "[{}]", "target" => apino, "message from Jetelina" => "the data is not yet")
    end

    return ret
end

function getAiChatCommand(payload::Dict)
    chatsentence::String = payload["chat_sentence"]
    ret = ""

    if !isnothing(chatsentence)
        cmd_id, score = JAiE5ChatController.getAiChatCommand(strip(chatsentence))

        if cmd_id != "CMD_NOT_FOUND"
            ret = Dict("result" => true, "action" => cmd_id, "score" => score)
        else
            ret = Dict("result" => false, "action" => cmd_id, "score" => score)
        end
    else
        ret = Dict("result" => false, "action" => "", "score" => "", "message from Jetelina" => "no input character")
    end

    return ret
end
"""
function execTableMigration(payload::Dict)

	execute migration not-Jetelna table to Jetelina table by ordering. 
    this function calls DBDataController.mig_execute_migration(tableName,stichwort)
	ordered table name is posted as the name 'tablename' in payload.

# Arguments
- payload::Dict: passed http data
"""
function execTableMigration(payload::Dict)
    if !isnothing(JSession.get())
        ret = ""
        tableName::Vector = payload["tablename"]
        stichwort::String = payload["pass"]
        if !isnothing(tableName)
            ret = DBDataController.mig_execute_migration(tableName, stichwort)
        end

        return ret
    else
        return nothing
    end
end
"""
function revertTableMigration(payload::Dict)

	revert migration Jetelna table to not-Jetelina table by ordering. 
    this function calls DBDataController.mig_revert_migration(tableName,stichwort)
	ordered table name is posted as the name 'tablename' in payload.

# Arguments
- payload::Dict: passed http data
"""
function revertTableMigration(payload::Dict)
    if !isnothing(JSession.get())
        ret = ""
        tableName::Vector = payload["tablename"]
        stichwort::String = payload["pass"]
        if !isnothing(tableName)
            ret = DBDataController.mig_revert_migration(tableName, stichwort)
        end

        return ret
    else
        return nothing
    end
end
end
