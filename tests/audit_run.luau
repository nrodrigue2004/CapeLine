-- Writes notes/Audit Report.md (tests/audit.luau; the plan: notes/Audit Plan.md)
--   lune run tests/audit_run.luau [report path]
local fs = require("@lune/fs")
local process = require("@lune/process")
local Config = require("../src/config")
local Audit = require("./audit")
local t0 = os.clock()
local f, c, n = Audit.run(Config)
local out = process.args[1] or "notes/Audit Report.md"
fs.writeFile(out, Audit.report(f, c, n) .. "\n")
print(string.format("%d findings in %.1f s, report at %s", #f, os.clock() - t0, out))
