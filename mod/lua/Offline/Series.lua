-- The series of the ordinary Arena on the screen: how many rounds a challenge has, the score, the next round, giving up,
-- and what the result window says after a round that was not the last. The rules are in Arena.lua.
return function(Server, log)
    local api = Server.Api
    local pace, series = api.pace, api.series
    require "UI/Arena/ComArena"

    local controls = setmetatable({}, { __mode = "k" })          -- the Arena page -> its buttons
    series.controls = controls
    -- the formation screen, as the button of an opponent opens it, but without asking for a ticket
    local function go()
        local run = series.state()
        if not run then return end
        -- a round that was cut off is fought again as it was: no formation to choose
        if run.fight and not GameMain:Instance():IsHaveBattle(BattleType.ENArena) then
            return HandlerArena.SendArenaAttack(-run.id, run.rank, DataMgr.Get(ArenaData):GetSelfData():Rank())
        end
        local roleId, name = -run.id, api.robotName(run.id)
        BattleFormationModel.OpenWnd({ formationType = FORMATION_LOG_TYPE.Attack, battleType = BattleType.ENArena,
            atkType = BattleFormationModel.AtkType.Atk, serId = 1, monsterId = { roleId = roleId, name = name },
            callBack = function() HandlerArena.SendArenaAttack(roleId, run.rank, DataMgr.Get(ArenaData):GetSelfData():Rank()) end },
            function(view) view:InitMonsterByArena(roleId, name) end)
    end
    local function draw(page)
        local c = controls[page]
        if not c then
            c = {}
            local y = page.txtCD.y - 102          -- above the line with the time that is left
            c.length = pace.plate(page, 104, y, 250, 88, 32, function()
                if series.state() then return end
                series.nextLength()
                draw(page)
            end)
            c.go = pace.plate(page, 362, y, 330, 88, 32, go)
            c.quit = pace.plate(page, 700, y, 200, 88, 32, function()
                if c.sure then
                    c.sure = false
                    if not series.giveUp() then GlobalFunc.ShowTipWin("Ronde masih berjalan") end
                else c.sure = true end
                draw(page)
            end)
            controls[page] = c
        end
        local run = series.state()
        c.sure = run and c.sure
        c.length.set(run and "BO" .. run.length .. "  " .. series.score(run) or "Seri: BO" .. series.length(), run ~= nil)
        c.go.root.visible, c.quit.root.visible = run ~= nil, run ~= nil
        if run then
            c.go.set(run.fight and "Kembali ke ronde " .. run.round or "Lanjut ronde " .. run.round, true)
            c.quit.set(c.sure and "Yakin?" or "Menyerah", c.sure)
        end
    end
    local refresh = ComArena.Refresh
    function ComArena:Refresh(...)
        refresh(self, ...)
        local good, err = pcall(draw, self)          -- the page works without these buttons
        if not good then log("arena series failed: " .. tostring(err)) end
    end

    -- A round that is not the last pays nothing: the win page with the three cards needs a reward, the plain one does not.
    local window = require(uiTable.WndBattleSettlement.script)
    local shown, close = window.OnShown, window.OnCloseEvent
    function window:OnShown(...)
        local result = self.data.battleType == BattleType.ENArena and DataMgr.Get(ArenaData):GetAttackResult()
        local round = result and result.series
        if round and round.on and self.data.winType == 2 then self.data.winType = 1 end
        shown(self, ...)
        if round then self.titleTxt.text = "BO" .. round.length .. "  " .. round.score end
    end
    function window:OnCloseEvent(...)
        -- its cards are only there on the page with the cards
        if self.battleType == BattleType.ENArena and self.type == 1 then DataMgr.Get(ArenaData):ClearAttackResult() end
        return close(self, ...)
    end
end
