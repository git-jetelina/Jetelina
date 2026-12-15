"""
module: Jetelina

Author: Ono keiji

Description:
    Main module for Jetelina v4.5.0.
    Defines the explicit compilation and dependency loading order from the lowest
    utility/adapter layers up to the core engine and HTTP.jl server layer,
    eliminating Genie framework dependencies and duplicate module inclusions.

functions
    up(; host::String, port::Int)  start the Jetelina HTTP server
"""
module Jetelina

using HTTP

export up

#===
  1. Foundation Layer: utilities, configuration, and logging
===#
include("engine/JFiles.jl")
include("engine/JMessage.jl")
include("engine/InitConfigManager.jl")
include("engine/ConfigManager.jl")
include("engine/JLog.jl")
include("engine/LogFileRotator.jl")

#===
  2. Database Adapter Layer: ordered from DataType -> SQLManager -> Controller
===#
# PostgreSQL
include("engine/db_adapters/postgres/PgDataTypeList.jl")
include("engine/db_adapters/postgres/PgSQLSentenceManager.jl")
include("engine/db_adapters/postgres/PgMigration.jl")
include("engine/db_adapters/postgres/PgIVMController.jl")
include("engine/db_adapters/postgres/PgTestDBController.jl")
include("engine/db_adapters/postgres/PgDBController.jl")

# MySQL
include("engine/db_adapters/mysql/MyDataTypeList.jl")
include("engine/db_adapters/mysql/MySQLSentenceManager.jl")
include("engine/db_adapters/mysql/MyMigration.jl")
include("engine/db_adapters/mysql/MyDBController.jl")

# Redis
include("engine/db_adapters/redis/RsDataTypeList.jl")
include("engine/db_adapters/redis/RsSQLSentenceManager.jl")
include("engine/db_adapters/redis/RsDBController.jl")

# MongoDB
include("engine/db_adapters/mongo/MonDataTypeList.jl")
include("engine/db_adapters/mongo/MonSQLSentenceManager.jl")
include("engine/db_adapters/mongo/MonDBController.jl")

#===
  3. Core Engine Layer: SQL analysis, DB execution, E5 inference, and timers
===#
include("engine/SQLAnalyzer.jl")
include("engine/InitApiSqlListManager.jl")
include("engine/ApiSqlListManager.jl")
include("engine/ApiAccessCounter.jl")
include("engine/DBDataController.jl")
include("engine/JAiE5ChatController.jl")
include("engine/TimerExecuter.jl")
include("engine/JTimer.jl")

#===
  4. Web & Server Layer: HTTP.jl router, session management, and controllers
===#
include("server/session.jl")
include("server/controllers/FileUploadController.jl")
include("server/controllers/GetDataController.jl")
include("server/controllers/PostDataController.jl")
include("server/router.jl")

"""
function up(; host::String = "0.0.0.0", port::Int = 8000)

    Register all HTTP endpoints and start the Jetelina HTTP.jl server.

# Arguments
- `host::String`: bind IP address (default: "0.0.0.0")
- `port::Int`: listening port number (default: 8000)
"""
function up(; host::String = "0.0.0.0", port::Int = 8000)
    Router.register_routes!()
    @info "Jetelina v4.5.0 (HTTP.jl) starting at http://$(host):$(port)"
    HTTP.serve(Router.ROUTER, host, port)
end

end # module Jetelina
