"""Make GameApplication.onCreate call the mod installer. usage: python3 -I hook_app.py GameApplication.smali"""
import sys

path = sys.argv[1]
text = open(path).read()
after = 'invoke-static {p0}, Lcom/ug/sdk/app/ApplicationHolder;->onCreate(Landroid/app/Application;)V\n'
assert text.count(after) == 1, 'unexpected GameApplication'
call = '\n    invoke-static {p0}, Loffline/ModInstaller;->install(Landroid/content/Context;)V\n'
open(path, 'w').write(text.replace(after, after + call))
