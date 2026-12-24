"""
module: FileUploadController

Author: Ono keiji

Description:
	csv file upload controller

functions
	read(csvfname::String) read csv file, then insert the csv data into DB.
	fup(req::HTTP.Request) upload the csv file from fileupload.html.
"""
module FileUploadController

using HTTP
using CSV, DataFrames
using Jetelina.JFiles, Jetelina.JLog, Jetelina.DBDataController, Jetelina.JMessage
import Jetelina.ConfigManager as j_config

JMessage.showModuleInCompiling(@__MODULE__)

export read, fup

"""
function read( csvfname::String )

	read csv file, then insert the csv data into DB.


# Arguments
- `csvfname: String`: csv file name. Expect string data of JC["fileuploadpath"] + <csv file name>.
"""
function read(csvfname::String)  
    # write to operationhistoryfile
    JLog.writetoOperationHistoryfile(string("create table", ",", csvfname))
	return DBDataController.dataInsertFromCSV(csvfname)
end

"""
function fup(req::HTTP.Request)

	upload the csv file from fileupload.html.
	caution: 'upfile'(html tag name) is depend on fileupload.html

# Arguments
- `req::HTTP.Request`: incoming HTTP multipart request
- return: Dict or String result
"""
function fup(req::HTTP.Request)
    multiparts = HTTP.parse_multipart_form(req)
    if !isnothing(multiparts) && !isempty(multiparts)
        csvfilename = ""
        for part in multiparts
            if part.name == "upfile" && !isempty(part.filename)
                csvfilename = JFiles.getFileNameFromRepoPath(part.filename)
                write(csvfilename, take!(part.data))
            end
        end

        if !isempty(csvfilename)
            return read(csvfilename)
        end
    end

    return Dict("result" => false, "message from Jetelina" => "No file uploaded")
end

end
