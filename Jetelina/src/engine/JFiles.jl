"""
module: JFiles

Author: Ono keiji

Description:
	determaine the path of Jetelina files

functions
	getFileNameFromConfigPath(fname)  get full path of Jetelina Configuration files
	getJsFileNameFromPublicPath(fname)  get full path of Jetelina public files
	getFileNameFromLogPath(fname)  get full path of Jetelina log files
	fileBackup(fname::String) back up the ordered file with date suffix. ex. <file>.txt -> <file>.txt.yyyymmdd-HHMMSS
	getFileNameFromModelPath(fname)	get full path of AI model and tokenizer files
	getFileNameFromDictionaryPath(fname) get full path of dictionary and SQL list files
	getFileNameFromRepoPath(fname) get full path of CSV repository files
"""
module JFiles

using Dates
using Jetelina.JMessage

JMessage.showModuleInCompiling(@__MODULE__)

export PROJECT_ROOT, getFileNameFromConfigPath, getFileNameFromModelPath,
       getFileNameFromDictionaryPath, getFileNameFromRepoPath,
       getJsFileNameFromPublicPath, getFileNameFromLogPath, fileBackup

const PROJECT_ROOT = normpath(joinpath(@__DIR__, "..", ".."))

"""
function getFileNameFromConfigPath(fname)

	get full path of Jetelina Configuration files 

# Arguments
- `fname: String`: target file name. expect String type, but not limited to that.
- return: full path of the tartget name. this path is under Genie zone.
"""
function getFileNameFromConfigPath(fname)
	return string(joinpath(PROJECT_ROOT, "config", fname))
end
"""
function getJsFileNameFromPublicPath(fname)

	get full path of Jetelina public files

# Arguments
- `fname: String`: target file name. expect String type, but not limited to that.
- return: full path of the tartget name. this path is under Genie zone.
"""
function getJsFileNameFromPublicPath(fname)
	return string(joinpath(PROJECT_ROOT, "public", "jetelina", "js", fname))
end
"""
function getFileNameFromLogPath(fname)

	get full path of Jetelina log files

# Arguments
- `fname: String`: target file name. expect String type, but not limited to that.
- return: full path of the tartget name. this path is under Genie zone.
"""
function getFileNameFromLogPath(fname)
	return string(joinpath(PROJECT_ROOT, "data", "logs", fname))
end
"""
function fileBackup(fname::String)

	back up the ordered file with date suffix. ex. <file>.txt -> <file>.txt.yyyymmdd-HHMMSS

# Arguments
- `fname::String`: target file name
"""
function fileBackup(fname::String)
	backupfilesuffix = Dates.format(now(), "yyyymmdd-HHMMSS")
	cp(fname, string(fname, backupfilesuffix), force = true)
end
"""
function getFileNameFromModelPath(fname)

	get full path of AI model and tokenizer files

# Arguments
- `fname: String`: target file name. expect String type, but not limited to that.
- return: full path of the target name under data/models/.
"""
function getFileNameFromModelPath(fname)
	return string(joinpath(PROJECT_ROOT, "data", "models", fname))
end

"""
function getFileNameFromDictionaryPath(fname)

	get full path of dictionary and SQL list files

# Arguments
- `fname: String`: target file name. expect String type, but not limited to that.
- return: full path of the target name under data/dictionaries/.
"""
function getFileNameFromDictionaryPath(fname)
	return string(joinpath(PROJECT_ROOT, "data", "dictionaries", fname))
end

"""
function getFileNameFromRepoPath(fname)

	get full path of CSV repository files

# Arguments
- `fname: String`: target file name. expect String type, but not limited to that.
- return: full path of the target name under data/repo/.
"""
function getFileNameFromRepoPath(fname)
	return string(joinpath(PROJECT_ROOT, "data", "repo", fname))
end

end
