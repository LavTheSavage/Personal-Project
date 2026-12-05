"""Adds INTERNET permission and the widget receiver to AndroidManifest.xml.
Run from the project root. Safe to run twice."""
import pathlib

path = pathlib.Path("android/app/src/main/AndroidManifest.xml")
s = path.read_text()
if "NudgeWidgetProvider" in s:
    print("Already patched.")
    raise SystemExit
if "android.permission.INTERNET" not in s:
    s = s.replace("<application",
                  '    <uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
receiver = """        <receiver android:name=".NudgeWidgetProvider" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/nudge_widget_info"/>
        </receiver>
"""
s = s.replace("</application>", receiver + "    </application>", 1)
path.write_text(s)
print("Patched AndroidManifest.xml")
