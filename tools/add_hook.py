"""Make the override of GuildBattleTowerMgr.lua that starts the offline mod.

The override is the game's own script plus one line, so it is generated, not stored.
usage: python3 -I add_hook.py WORK_DIR ../mod/lua
"""
import glob, os, sys

work, mod = sys.argv[1:3]
found = glob.glob(os.path.join(work, 'lua/lua/guildbattle/mgr/guildbattletowermgr.lua.txt'))
assert found, 'original script not found, run extract.py first'
text = open(found[0], 'rb').read()
marker = b'return GuildBattleTowerMgr'
at = text.rindex(marker)
hook = b'require("Offline/Boot") -- offline mod hook\n'
target = os.path.join(mod, 'GuildBattle/Mgr/GuildBattleTowerMgr.lua')
os.makedirs(os.path.dirname(target), exist_ok=True)
open(target, 'wb').write(text[:at] + hook + text[at:])
print('written', target)
