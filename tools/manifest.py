import os
PI_WORK = os.environ.get('PI_WORK', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'work'))
try:
    from loguru import logger; logger.remove()
except Exception: pass
from androguard.core.apk import APK
from lxml import etree
import re
a=APK(os.path.join(PI_WORK, 'apk/com.anotherworld.android.apk'))
print('pkg',a.get_package(),'vc',a.get_androidversion_code(),'vn',a.get_androidversion_name(),'min',a.get_min_sdk_version(),'target',a.get_target_sdk_version())
print('app',a.get_attribute_value('application','name'))
print('main',a.get_main_activity())
print('activities',a.get_activities()[:25])
s=etree.tostring(a.get_android_manifest_xml()).decode()
for k in ['isSplitRequired','requiredSplitTypes','extractNativeLibs','splitTypes','debuggable','networkSecurityConfig','usesCleartextTraffic','sharedUserId']:
    for m in re.finditer(k+r'="[^"]*"',s): print(m.group())
