-- What Idle Survivors' client got wrong or left to its street board, in the parts Plague Invader has as well. Called by
-- Boot once the client's scripts are there.
return function(Server, log)
    local api = Server.Api

    ---------------------------------------------------------------- mini games
    -- the difficulties of Digital Storm have no kind in the tables; the client files them by it
    function DigitalStomModel.StructureDifficulty()
        local rows = ConfigMgr.Get(ConfigData.BaseBlockBasics)
        for i = 1, rows:GetCount() do
            local row = rows:GetByIndex(i)
            local kind = row.type or 1
            DigitalStomModel.CfgInfo[kind] = DigitalStomModel.CfgInfo[kind] or {}
            DigitalStomModel.CfgInfo[kind][row.difficulty] = row
        end
    end
    local difficulties = DigitalStomModel.GetCfgList
    function DigitalStomModel.GetCfgList(...)
        if next(DigitalStomModel.CfgInfo) == nil then DigitalStomModel.StructureDifficulty() end
        return difficulties(...)
    end

    -- an unfinished run is kept again
    function HandlerGodGun.SendSetSuperShotInfo(integral, chapterInfo, pause)
        HandlerServer.SendClientCall(netEventIDs.ProtoID_SetSuperShotInfo, "chapterInfo", chapterInfo or "", "integral", integral or 0,
            "pause", pause or 0)
    end
    function HandlerDigital.SendRoleBattleStay(id, integer, stageInfo, pause)
        HandlerServer.SendClientCall(netEventIDs.ProtoID_PlayerDigitalStormBattleStay, "id", id, "integer", integer,
            "stageInfo", stageInfo, "pause", pause or 0)
    end

    -- the giant game started from the Game Machine: no parameters, and giving up has to be told to the server
    local enter, finish = HappyGiantMain.EnterGaint, HappyGiantMain.DoEventResult
    function HappyGiantMain:EnterGaint(data, param) return enter(self, data, param or {}) end
    function HappyGiantMain:DoEventResult(result, gaveUp)
        if not gaveUp or self:GetBattleType() ~= SmallGame_Type.System then return finish(self, result, gaveUp) end
        self:SetGameState(HappyGiantMain.State.Fail)
        HandlerGiant.KyojinBattleEnd(GiantData:GetBaseId(), GiantData:GetStage() - 1)
    end

    -- a game closes without the board's clouds
    function SceneManager:HideMiniGame(name, after)
        if UIWindManage.IsShowWind(name) then UIWindManage.HideWind(name) end
        if after then after() end
    end
end
