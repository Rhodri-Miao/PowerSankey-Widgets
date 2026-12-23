import subprocess
from pathlib import Path
import json,plistlib,sys
app=Path(sys.argv[1])/'Contents'
extension=app/'PlugIns/PowerFlowWidget.appex/Contents'
version=sys.argv[2]
linked = '--linked' in sys.argv[3:]
base = 'io.github.rhodri-miao.PowerSankeyWidgets'
name = 'PowerSankey Live' if linked else 'PowerSankey Widgets'
executable = 'PowerSankeyLive' if linked else 'PowerSankeyWidgets'
scheme = 'powersankeylive' if linked else 'powersankeybranches'
common = dict(CFBundleName=name, CFBundleDisplayName=name,
              CFBundleDevelopmentRegion='zh-Hans', CFBundleLocalizations=['zh-Hans'],
              CFBundleInfoDictionaryVersion='6.0', CFBundleShortVersionString='1.1.0',
              CFBundleVersion=version, CFBundleSupportedPlatforms=['MacOSX'],
              LSMinimumSystemVersion='15.0', DTPlatformName='macosx')
host = dict(CFBundleIdentifier=base, CFBundleExecutable=executable, CFBundlePackageType='APPL',
            LSUIElement=True, LSMultipleInstancesProhibited=True, CFBundleIconFile='Branches.icns',
            CFBundleURLTypes=[dict(CFBundleURLName=base, CFBundleURLSchemes=[scheme])])
widget = dict(CFBundleIdentifier=base+'.Flow', CFBundleExecutable='PowerFlowWidget',
              CFBundlePackageType='XPC!', NSExtension={'NSExtensionPointIdentifier':'com.apple.widgetkit-extension'})
for path, vals in [(app, host), (extension, widget)]:
    (path/'MacOS').mkdir(parents=True, exist_ok=True)
    (path/'Resources').mkdir(exist_ok=True)
    (path/'Info.plist').write_bytes(plistlib.dumps({**common, **vals}))
# Emit the static AppIntents descriptor for a single widget with boolean parameters in CLI builds.
def title(text):return dict(key=text,alternatives=[])
def toggle(name,desc,default=True):
 value=dict(primitive=dict(wrapper=dict(typeIdentifier=1)))
 return dict(name=name,title=title(desc),capabilities=1,dynamicOptionsSupport=0,inputConnectionBehavior=0,isInput=False,isOptional=False,resolvableInputTypes=[dict(kindValue=0,valueType=value)],typeSpecificMetadata=['LNValueTypeSpecificMetadataKeyDefaultValue',dict(int=dict(wrapper=int(default)))],valueType=value)
protocol='com.apple.link.systemProtocol.WidgetConfiguration'
kind='FlowSettings'
module='PowerFlowWidget'
mangled='15PowerFlowWidget0B8SettingsV'
definition=dict(identifier=kind,fullyQualifiedTypeName=module+'.'+kind,mangledTypeName=mangled,mangledTypeNameV2=mangled,mangledTypeNameByBundleIdentifier={},mangledTypeNameByBundleIdentifierV2={},title=title("功率流"),descriptionMetadata=dict(descriptionText=title("选择图表样式和显示的读数。"),searchKeywords=[]),isDiscoverable=False,openAppWhenRun=False,authenticationPolicy=0,availabilityAnnotations=dict(LNPlatformNameWildcard=dict(introducedVersion='*')),parameters=[toggle("bars","使用功率条",False),toggle("battery","显示电池电量"),toggle("labels","显示支路功率"),toggle("timestamp","显示采样时间")],systemProtocols=[protocol],systemProtocolMetadata=[protocol,dict(empty={})],systemProtocolMetadataV2=[protocol,dict(empty={})],typeSpecificMetadata=[],outputFlags=8,presentationStyle=0,supportedModes=1,effectiveBundleIdentifiers=[],requiredCapabilities=[],isAuthPolExplicit=False,assistantDefinedSchemaTraits=[],assistantDefinedSchemas=[],visibilityMetadata=dict(assistantOnly=False,isDiscoverable=True))
out=dict(version=1,actions={kind:definition},assistantEntities=[],assistantIntentNegativePhrases=[],assistantIntents=[],autoShortcuts=[],entities={},enums=[],generator=dict(name='PowerSankey',version=version),queries={},negativePhrases=[],shortcutTileColor=14)
p=extension/'Resources/Metadata.appintents'
p.mkdir(exist_ok=True)
(p/'extract.actionsdata').write_text(json.dumps(out,ensure_ascii=False))
(p/'version.json').write_text(json.dumps(dict(version='3.0',toolsVersion=subprocess.check_output(['xcrun','--show-sdk-build-version'],text=True).strip())))
