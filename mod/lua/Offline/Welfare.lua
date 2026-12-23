-- Daily sign-in and the mailbox.
return function(api)
    local H, ok, send, cfg = api.H, api.ok, api.send, api.cfg

    ------------------------------------------------------------ sign-in
    local function signState()
        local S = api.save()
        S.signIn = S.signIn or { no = 0, periods = 1, last = "" }
        return S.signIn
    end

    local function lastDay()
        local days, t = 1, ConfigMgr.Get(ConfigData.BaseSignInReward)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.order > days then days = row.order end
        end
        return days
    end

    -- status 1 = can claim today, 3 = already claimed
    local function signRecord()
        local s = signState()
        local claimed = (s.last or "") >= os.date("%Y%m%d")        -- also when the clock was set back
        local no = s.no
        if not claimed then
            no = s.no + 1
            if no > lastDay() then no = 1 end
        end
        return { roleId = api.ROLE_ID, key = api.ROLE_ID, no = no, status = claimed and 3 or 1,
            status2 = 3, periods = s.periods }
    end

    function H.ProtoID_GetSignInRewardInfo()
        ok("ProtoID_GetSignInRewardInfo", { roleSignInReward = signRecord() })
    end

    function H.ProtoID_SignInReward()
        local s, record = signState(), signRecord()
        if record.status ~= 1 then
            send("ProtoID_SignInReward", 0, { msg = "sudah check-in hari ini" })
            return
        end
        local rewards, maxPeriod, t = {}, 1, ConfigMgr.Get(ConfigData.BaseSignInReward)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.endCount and row.endCount > maxPeriod then maxPeriod = row.endCount end
        end
        local period = math.min(s.periods, maxPeriod)
        for i = 1, t:GetCount() do
            local row = t:GetByIndex(i)
            if row and row.order == record.no and row.beginCount <= period and row.endCount >= period then
                rewards = api.giftRewards(row.reward)
                break
            end
        end
        if record.no <= s.no then s.periods = s.periods + 1 end
        s.no, s.last = record.no, os.date("%Y%m%d")
        api.grant(rewards)
        api.markDirty()
        ok("ProtoID_SignInReward", { roleSignInReward = signRecord(), rewardList = rewards })
    end

    ------------------------------------------------------------ mail
    local function mails()
        local S = api.save()
        if not S.mail then
            S.mail = { {
                id = 1, title = "Selamat datang kembali", senderName = "Mode Offline",
                content = "Server resmi sudah tutup. Progres di sini tersimpan di HP kamu. Selamat main!",
                sendTime = os.time() * 1000, expire = -1, expireTime = -1, type = 1, case = 0, state = 0,
                receiveTime = 0, titleParamList = "", contentParamList = "", systemJump = "",
                gift = { { a = 1502000, b = 12 }, { a = 1504000, b = 4 }, { a = 3004010, b = 2 } },
            } }
            api.markDirty()
        end
        return S.mail
    end

    local function find(id)
        for _, m in ipairs(mails()) do if m.id == tonumber(id) then return m end end
    end

    local function claim(m)
        m.state, m.receiveTime = 2, os.time() * 1000
        if m.gift and #m.gift > 0 then api.grant(m.gift) end
        api.markDirty()
    end

    -- other modules send their rewards with this
    function api.mail(title, content, gift)
        local list, last = mails(), 0
        for _, m in ipairs(list) do last = math.max(last, m.id) end
        table.insert(list, 1, { id = last + 1, title = title, senderName = "Mode Offline", content = content,
            sendTime = os.time() * 1000, expire = -1, expireTime = -1, type = 1, case = 0, state = 0,
            receiveTime = 0, titleParamList = "", contentParamList = "", systemJump = "", gift = gift or {} })
        api.markDirty()
    end

    function H.ProtoID_GetMailList() ok("ProtoID_GetMailList", { mailList = api.copy(mails()) }) end

    function H.ProtoID_NotifyNewMail() end

    function H.ProtoID_OpenMail(p)
        local m = find(p.mailId)
        if not m then send("ProtoID_OpenMail", 0, { msg = "surat tidak ada" }) return end
        if m.state == 0 then m.state = 1 api.markDirty() end
        ok("ProtoID_OpenMail", { roleMail = api.copy(m) })
    end

    function H.ProtoID_OpenAllMail()
        local ids = {}
        for _, m in ipairs(mails()) do
            if m.state == 0 then m.state, ids[#ids + 1] = 1, m.id end
        end
        api.markDirty()
        ok("ProtoID_OpenAllMail", { mailIdList = ids })
    end

    function H.ProtoID_ReceiveMailGift(p)
        local m = find(p.mailId)
        if not m or m.state == 2 then send("ProtoID_ReceiveMailGift", 0, { msg = "sudah diambil" }) return end
        claim(m)
        ok("ProtoID_ReceiveMailGift", { mailId = m.id })
    end

    function H.ProtoID_ReceiveAllMailGift()
        local ids = {}
        for _, m in ipairs(mails()) do
            if m.state ~= 2 then
                claim(m)
                ids[#ids + 1] = m.id
            end
        end
        ok("ProtoID_ReceiveAllMailGift", { mailIdList = ids })
    end

    function H.ProtoID_DeleteMail(p)
        local gone = {}
        for _, id in ipairs(api.split(p.mailIds)) do gone[id] = true end
        local keep, removed = {}, {}
        for _, m in ipairs(mails()) do
            local hasUnclaimed = m.state ~= 2 and m.gift and #m.gift > 0
            if gone[m.id] and not hasUnclaimed then removed[#removed + 1] = m.id else keep[#keep + 1] = m end
        end
        api.save().mail = keep
        if #removed > 0 then api.markDirty() end
        ok("ProtoID_DeleteMail", { mailIds = table.concat(removed, ",") })
    end

    api.onEnterGame[#api.onEnterGame + 1] = function()
        H.ProtoID_GetMailList()
        H.ProtoID_GetSignInRewardInfo()
    end
end
