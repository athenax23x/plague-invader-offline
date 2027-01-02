-- The series of the ordinary Arena on the screen: how many rounds a challenge has, the score, the next round, giving up,
-- the news of the ladder (RivalPages.lua),
-- whether fights are tactical (Pace.lua) or the game's own,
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
    -- the button of the game's own pages at 0.58 of its 400 x 140; it shrinks around its middle
    local function button(page, x, y, press)
        local b = { root = UIPackage.CreateObject("公共ICON", "BtnCommon") }
        b.root:SetScale(0.58, 0.58)
        b.root:SetXY(x - 84, y - 29)
        b.root.onClick:Set(press, b)
        page:AddChild(b.root)
        function b.set(text, on)
            b.root.title = text
            b.root:GetController("Ctrl_Color"):SetSelectedIndex(on and 0 or 1)
        end
        return b
    end
    local function draw(page)
        local c = controls[page]
        if not c then
            c = {}
            local y = page.txtCD.y - 98          -- above the line with the time that is left
            c.length = button(page, 40, y, function()
                if series.state() then return end
                series.nextLength()
                draw(page)
            end)
            c.go = button(page, 296, y, go)
            -- in its place while no series is going
            c.news = button(page, 296, y, function()
                api.rivals.gazetteOpen()
                draw(page)
            end)
            c.quit = button(page, 552, y, function()
                if c.sure then
                    c.sure = false
                    if not series.giveUp() then GlobalFunc.ShowTipWin("Ronde masih berjalan") end
                else c.sure = true end
                draw(page)
            end)
            c.mode = button(page, 808, y, function()
                pace.set("on", not pace.settings().on)
                GlobalFunc.ShowTipWin(pace.settings().on and "Arena taktis: susun posisi dan arahkan hero" or "Arena asli: seperti game aslinya")
                draw(page)
            end)
            -- Build 21.3: the reserve hero, automatic (the best off the field) or pinned by the player.
            -- Build 21.3b: he is picked from the game's own list (api.choose, Mastery.lua), the one of specializations.
            -- Build 21.4: one snapshot of the roster for the whole list, the pinned hero taken from it (no scan per row)
            c.pick = button(page, 296, y - 90, function()
                local snap = api.bvb.snapshot()
                local list, rec, why = snap.list, snap.rec, snap.why
                local options = { { name = "Otomatis",
                    text = rec and "Rekomendasi: " .. api.bvb.name(rec) .. (why and " (" .. why .. ")" or "") or "Belum ada hero cadangan",
                    icon = "" } }
                local now = snap.picked and (snap.index + 1) or 1
                for i, cand in ipairs(list) do
                    local h = api.save().heroes[cand.id]
                    local base = h and api.cfg("BaseHero", h.baseId)
                    local good, icon = pcall(HeroModel.GetHeroProfessionImage, base and base.profession or 1)
                    options[i + 1] = { name = api.bvb.name(cand.id), icon = good and icon or "",
                        text = "Bintang " .. cand.star .. "   Lv " .. cand.lv .. (cand.id == rec and "   Rekomendasi" or "") }
                end
                api.choose(options, now, "Cadangan masuk saat hero di lapangan gugur", function(place)
                    local want = place > 1 and list[place - 1] and list[place - 1].id or nil
                    if place > 1 and not want then return false end
                    if not api.bvb.setReserve(want) then return false end
                    draw(page)
                    return true
                end)
            end)
            -- the game's settings, where the sizes of Sight.lua are: its own gear under its own rule button
            c.sizes = UIPackage.CreateObject("公共ICON", "BtnIcon")
            c.sizes:SetSize(page.btnRule.width, page.btnRule.height)
            c.sizes:SetXY(page.btnRule.x, page.btnRule.y + page.btnRule.height + 24)
            c.sizes:GetController("Ctrl_Type"):SetSelectedIndex(3)
            c.sizes.onClick:Set(function() UIWindManage.ShowWind("WndSettingUI", { arena = true }) end, c)
            page:AddChild(c.sizes)
            controls[page] = c
        end
        local run = series.state()
        c.sure = run and c.sure
        c.length.set(run and "BO" .. run.length .. "  " .. series.score(run) or "Seri: BO" .. series.length(), false)
        c.go.root.visible, c.quit.root.visible, c.news.root.visible = run ~= nil, run ~= nil, run == nil
        local unread = api.rivals.unread()
        c.news.set(unread > 0 and "Kabar (" .. math.min(unread, 40) .. ")" or "Kabar", unread > 0)
        if run then
            c.go.set(run.fight and "Kembali ke ronde " .. run.round or "Lanjut ronde " .. run.round, true)
            c.quit.set(c.sure and "Yakin?" or "Menyerah", c.sure)
        end
        local on = pace.settings().on
        c.mode.set(on and "Mode: taktis" or "Mode: asli", on)
        c.sizes.visible = on
        local picked = api.bvb.picked()
        c.pick.set(picked and "Cadangan: " .. api.bvb.name(picked) or "Cadangan: otomatis", picked ~= nil)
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
