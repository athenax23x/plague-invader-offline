-- What the game's own windows tell about the rivals of Rivals.lua: an opponent's card says who somebody is and leads to a
-- profile (the game's notice window) and the last fights (its battle report); the Arena's list says who wants a rematch.
return function(api)
    local rivals = api.rivals
    local PROFILE, FIGHTS = "ui://资源_公共资源/anniu_xt01_paihangbang", "ui://资源_公共资源/anniu_jjc_04"          -- the game's own pictures

    -- the notice window with other pages: { { title, text } }
    function rivals.show(title, pages)
        UIWindManage.ShowWind("NoticeMain", { title = title, pages = pages })
    end
    function rivals.gazetteOpen()
        rivals.show("Kabar Arena", rivals.gazette())
        rivals.seen()
    end

    api.patchWindows({ rivalPages = function()
        local Notice = require(uiTable.NoticeMain.script)
        local shown, close = Notice.OnShown, Notice.OnBtnClose
        function Notice:OnShown()
            local own = self.data and self.data.pages
            self.comBg:GetChild("txtTitle").text = own and self.data.title or L(500511)
            if not own then return shown(self) end
            self.selectIndex, self.listData = 1, {}
            for i, page in ipairs(own) do
                local entity = GameNoticeEntity.New()
                entity:Parse({ Id = i, title = page[1], context = page[2], subscript = 0 })
                self.listData[i] = entity
            end
            self.Ctrl_Null:SetSelectedIndex(0)
            self:OnShowNoticeList()
        end
        function Notice:OnBtnClose()
            if self.data and self.data.pages then return UIWindManage.HideWind("NoticeMain") end
            return close(self)
        end

        local Card = require(uiTable.ChatPlayerInfo.script)
        local draw, chat, fight = Card.RefreshUI, Card.OnChatClick, Card.OnFightClick
        -- a rival of the ordinary Arena's ladder; the cup and the bigger arenas number theirs the same way but have cards of
        -- their own
        local function rivalOf(card)
            local id = -(tonumber(card.roleInfo and card.roleInfo.roleId) or 0)
            return id > 0 and card.data.type ~= OTHER_ROLE_INFO_TYPE.ChampionBattle and api.cfg("BaseArenaNpc", id) and id or nil
        end
        local icons = setmetatable({}, { __mode = "k" })
        function Card:RefreshUI()
            draw(self)
            local id = rivalOf(self)
            local own = icons[self] or { self.BtnChat.icon, self.BtnFight.icon }
            icons[self] = own
            self.rival = id or false
            self.BtnChat.title, self.BtnFight.title = id and "Profil" or L(500210), id and "Riwayat" or L(700113)
            self.BtnChat.icon, self.BtnFight.icon = id and PROFILE or own[1], id and FIGHTS or own[2]
            if not id then return end
            self.txtServer.text, self.txtGuild.text = rivals.summary(id)
            self.Ctrl_Type:SetSelectedIndex(1)          -- the game's state with these two buttons
        end
        function Card:OnChatClick()
            if not self.rival then return chat(self) end
            rivals.show(api.robotName(self.rival), rivals.profile(self.rival))
        end
        function Card:OnFightClick()
            if not self.rival then return fight(self) end
            local list = {}
            for i, record in ipairs(rivals.fights(self.rival)) do
                list[i] = SkyArenaRecordEntity.New()
                list[i]:Parse(record)
            end
            -- the report leads to the card of the other one: neither stays open below
            UIWindManage.HideWind("ChatPlayerInfo")
            UIWindManage.HideWind("WndBattleLog")
            UIWindManage.ShowWind("WndBattleLog", { skyArenaRecordEntityList = list })
        end

        require "UI/Arena/ComArena"
        local row = ComArena.RankItemRenderer
        function ComArena:RankItemRenderer(index, item)
            row(self, index, item)
            local id = -(tonumber(self.targetList[index + 1]:RoleId()) or 0)
            if id > 0 and rivals.wantsRematch(id) then item:GetChild("btnChallenge").text = "Rematch" end
        end
    end })
end
