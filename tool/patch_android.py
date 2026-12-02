"""Adds the permissions and receivers Lel needs to AndroidManifest.xml.
Run from the project root after `flutter create`. Safe to run twice."""
import pathlib

path = pathlib.Path("android/app/src/main/AndroidManifest.xml")
s = path.read_text()
if "ScheduledNotificationReceiver" in s:
    print("Already patched.")
    raise SystemExit

perms = """    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>
"""
receivers = """        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver"/>
"""
s = s.replace("<application", perms + "    <application", 1)
s = s.replace("</application>", receivers + "    </application>", 1)
s = s.replace('android:label="lel"', 'android:label="Lel"')
path.write_text(s)
print("Patched AndroidManifest.xml")
