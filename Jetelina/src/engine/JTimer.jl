"""
module: JTimer

Author: Ono keiji

Description:
	Initialize and start background timer tasks (log file rotation and API access counter)
	when the Jetelina module is loaded.

functions
	__init__()  initialize and start LogFileRotator and ApiAccessCounter
"""
module JTimer

using Jetelina.JMessage, Jetelina.LogFileRotator, Jetelina.ApiAccessCounter

JMessage.showModuleInCompiling(@__MODULE__)

"""
function __init__()

	auto start timer processes when the server starting
"""
function __init__()
	@info "=== JTimer init ==="
	LogFileRotator.main()
	ApiAccessCounter.main()
end

end # module JTimer

