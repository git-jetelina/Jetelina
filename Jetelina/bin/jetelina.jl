"""
script: jetelina.jl

Author: Ono keiji

Description:
    Entry point script to activate the Jetelina project environment
    and launch the HTTP.jl server.
"""
using Pkg
Pkg.activate(normpath(joinpath(@__DIR__, "..")))

using Jetelina
Jetelina.up(host = "0.0.0.0", port = 8000)
