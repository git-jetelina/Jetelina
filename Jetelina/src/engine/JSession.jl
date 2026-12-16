"""
module: JSession

Author: Ono keiji

Description:
	manage user session data using ReentrantLock and Julia's task_local_storage,
	eliminating GenieSession dependencies while maintaining full compatibility.

functions
	create_session!(uname, id, default_dbtype)  create and store a new session
	get_session_by_id(sid)                      retrieve valid session by session ID
	attach_session!(sid)                        bind session to current task context
	clear_session_by_id(sid)                    clear and delete session by session ID
	set(un,id)                                  set ordered session data
	get()                                       get session data
	clear()                                     clear session data
	setDBType(d)                                set using data base type: postgresql/mysql/redis....
	getDBType()                                 get current data base type is using by a login user
"""
module JSession

using UUIDs, Dates
using Jetelina.JMessage

JMessage.showModuleInCompiling(@__MODULE__)

export set, get, clear, setDBType, getDBType

mutable struct SessionData
	uname::String
	uid::Int
	dbtype::String
	expires_at::DateTime
end

const SESSIONS = Dict{String, SessionData}()
const SESSION_LOCK = ReentrantLock()
const SESSION_TTL = Hour(24)

"""
function __init__()

	this is the session initialize
"""
function __init__()
	@info "==========JSession init================"
end

"""
function create_session!(uname::String, id::Int, default_dbtype::String="postgresql")

	create a new session entry and bind it to the current task context

# Arguments
-uname::String  login user name
-id::Int  login user id
-default_dbtype::String  initial database type (default: "postgresql")
-return: String  newly generated session ID
"""
function create_session!(uname::String, id::Int, default_dbtype::String="postgresql")::String
	sid = string(uuid4())
	s = SessionData(uname, id, default_dbtype, now() + SESSION_TTL)
	lock(SESSION_LOCK) do
		SESSIONS[sid] = s
	end
	task_local_storage(:jetelina_session, s)
	task_local_storage(:jetelina_sid, sid)
	return sid
end

"""
function get_session_by_id(sid::Union{String, Nothing})

	retrieve an active session by session ID and extend its expiration TTL

# Arguments
-sid::Union{String, Nothing}  session ID string
-return: Union{SessionData, Nothing}  active SessionData or nothing
"""
function get_session_by_id(sid::Union{String, Nothing})::Union{SessionData, Nothing}
	isnothing(sid) && return nothing
	lock(SESSION_LOCK) do
		if haskey(SESSIONS, sid)
			s = SESSIONS[sid]
			if now() < s.expires_at
				s.expires_at = now() + SESSION_TTL
				return s
			else
				delete!(SESSIONS, sid)
			end
		end
		return nothing
	end
end

"""
function attach_session!(sid::Union{String, Nothing})

	bind the session corresponding to sid into the current task local storage

# Arguments
-sid::Union{String, Nothing}  session ID string
-return: Union{SessionData, Nothing}  bound SessionData or nothing
"""
function attach_session!(sid::Union{String, Nothing})::Union{SessionData, Nothing}
	s = get_session_by_id(sid)
	task_local_storage(:jetelina_session, s)
	task_local_storage(:jetelina_sid, sid)
	return s
end

"""
function clear_session_by_id(sid::Union{String, Nothing})

	remove the specified session from the session store and unbind from current task

# Arguments
-sid::Union{String, Nothing}  session ID string
"""
function clear_session_by_id(sid::Union{String, Nothing})
	isnothing(sid) && return
	lock(SESSION_LOCK) do
		delete!(SESSIONS, sid)
	end
	task_local_storage(:jetelina_session, nothing)
end

"""
function _current()

	internal helper to fetch the SessionData bound to the current task

# Arguments
-return: Union{SessionData, Nothing}  current SessionData or nothing
"""
function _current()::Union{SessionData, Nothing}
	return Base.get(task_local_storage(), :jetelina_session, nothing)
end

"""
function set(un,id)

	set ordered session data

# Arguments
-un:String  login user name
-id:Int  login user id
"""
function set(un, id)
	s = _current()
	if isnothing(s)
		sid = create_session!(string(un), Int(id))
		task_local_storage(:new_sid, sid)
	else
		s.uname = string(un)
		s.uid = Int(id)
	end
end

"""
function get()

	get session data

# Arguments
-return: Tuple: (uname::String,uid::Int) or nothing
"""
function get()
	s = _current()
	if !isnothing(s)
		return s.uname, s.uid
	else
		return nothing
	end
end

"""
function clear()

	clear session data
"""
function clear()
	sid = Base.get(task_local_storage(), :jetelina_sid, nothing)
	clear_session_by_id(sid)
end

"""
function setDBType(d::String)

	set using data base type: postgresql/mysql/redis....
	this session is set with configuration parameter 'dbtype', but will switch order by user managing

# Arguments
-d:String: data base type postgresql/mysql/redis....
"""
function setDBType(d)
	d = replace(string(d), "\"" => "")
	s = _current()
	if !isnothing(s)
		s.dbtype = d
	end
end

"""
function getDBType()

	get current data base type is using by a login user

# Arguments
-return: String: data base type: postgresql/mysql/redis...
"""
function getDBType()
	s = _current()
	return isnothing(s) ? "" : s.dbtype
end

end # module JSession
