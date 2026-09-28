# -*- coding: utf-8 -*-
# test_init.py — Init.lua: namespace, VERSION, SafeCall, CountTable, Log fallback.

def run(lua, check, exec_):
    check('addon namespace exists', 'tostring(DecorLumberProfit ~= nil)', 'true')
    check('addon name', 'DecorLumberProfit.NAME', 'DecorLumberProfit')
    check('addon version', 'DecorLumberProfit.VERSION', '2.7.2')
    check('addon db schema v2', 'DecorLumberProfit.DB_SCHEMA', '2')
    exec_('ADDON_SC_OK, ADDON_SC_VAL = DecorLumberProfit.SafeCall(function(a, b) return a + b end, 2, 3)')
    check('safecall ok', 'tostring(ADDON_SC_OK)', '5')
    check('safecall single extra return dropped', 'tostring(ADDON_SC_VAL)', 'nil')
    exec_('ADDON_SC_E = DecorLumberProfit.SafeCall(function() error("kablam") end)')
    check('safecall error -> nil', 'tostring(ADDON_SC_E)', 'nil')
    check('safecall non-function -> nil', 'tostring((function() local ok, _ = DecorLumberProfit.SafeCall(nil) return ok end)())', 'nil')
    check('count empty', 'DecorLumberProfit.CountTable({})', '0')
    check('count non-table', 'DecorLumberProfit.CountTable(nil)', '0')
    exec_('ADDON_CT = DecorLumberProfit.CountTable({ a = 1, b = 2, c = 3 })')
    check('count 3', 'ADDON_CT', '3')
    exec_('ADDON_NOW = DecorLumberProfit.Now()')
    check('now returns number', 'type(ADDON_NOW)', 'number')
    exec_('ADDON_RK, ADDON_RN = DecorLumberProfit.RealmContext()')
    check('realm context returns strings', 'tostring(type(ADDON_RK) == "string")', 'true')
    exec_('ADDON_T = { x = 1, y = 2 }; DecorLumberProfit.Wipe(ADDON_T)')
    check('wipe clears table', 'DecorLumberProfit.CountTable(ADDON_T)', '0')
    # Diag must report the version owned by Init (single source).
    check('diag version tracks init', 'tostring(string.find(DecorLumberProfitDiag.ADDON_VERSION, "2.7.2", 1, true) ~= nil)', 'true')
