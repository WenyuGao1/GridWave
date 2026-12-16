"""Regenerate the checked-in native Xcode project. No dependency manager."""
from pathlib import Path
import hashlib, plistlib, json
P=Path("GridWave.xcodeproj")
names=['GridWave','GridWaveWidget','GridWaveTests']
# Keep the shipped identities and intent module names for existing widgets and preferences.
ids=['$(GRIDWAVE_BUNDLE_ID)'+s for s in ('','.Widget','.Tests')]
objects={}
def uid(s):return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
def item(key,isa,**props):
    objects[uid(key)]=dict(isa=isa,**props)
    return uid(key)
def configs(name,settings):
    a=[]
    for mode in ['Debug','Release']:
        args=dict(settings)
        if not name:
            args.update(SWIFT_OPTIMIZATION_LEVEL='-Onone' if mode=='Debug' else '-O',
                ONLY_ACTIVE_ARCH='YES' if mode=='Debug' else 'NO',
                DEBUG_INFORMATION_FORMAT='dwarf' if mode=='Debug' else 'dwarf-with-dsym',
                SWIFT_ACTIVE_COMPILATION_CONDITIONS='DEBUG' if mode=='Debug' else '',
                ENABLE_TESTABILITY='YES' if mode=='Debug' else 'NO')
        a.append(item(name+mode,'XCBuildConfiguration',name=mode,buildSettings=args))
    return item('configs'+name,'XCConfigurationList',buildConfigurations=a,defaultConfigurationName='Release',defaultConfigurationIsVisible='0')
def ref(path,t):
    return item(path,'PBXFileReference',lastKnownFileType=t,path=path,sourceTree='<group>')
def group(name,children):return item('group'+name,'PBXGroup',name=name,children=children,sourceTree='<group>')
def build(n,r,**p):return item(n+r,'PBXBuildFile',fileRef=r,**p)
refs={};groups=[]
for d in ['Shared','App','Widget','Tests']:
    refs[d]=[ref(str(f),'sourcecode.swift') for f in sorted(Path(d).glob('*.swift'))]
    groups.append(group(d,refs[d]))
icon=ref('Resources/AppIcon.icon','folder.iconcomposer.icon')
res=[ref('Resources/'+f,t) for f,t in [('Catalog.json','text.json'),('Archive','folder')]]
res.append(item('strings','PBXVariantGroup',children=[item(l,'PBXFileReference',name=l,path='Resources/'+l+'.lproj/Localizable.strings',lastKnownFileType='text.plist.strings',sourceTree='<group>') for l in ('en','zh-Hans')],name='Localizable.strings',sourceTree='<group>'))
fixture=ref('Tests/Fixtures','folder')
groups.append(group('Resources',res+[icon,fixture,ref('GridWave.entitlements','text.plist.entitlements')]))
products=[item('product'+n,'PBXFileReference',explicitFileType='wrapper.'+t,path=n+'.'+e,sourceTree='BUILT_PRODUCTS_DIR') for n,t,e in zip(names,['application','app-extension','cfe-bundle'],['app','appex','xctest'])]
pg=group('Products',products); targets=[]
for i,n in enumerate(names):
    src=refs['Shared']+refs[['App','Widget','Tests'][i]]
    if i==2:src+=refs["Widget"]+[uid("App/DashboardMixRow.swift")]
    phases=[item(n+typ,'PBX'+typ+'BuildPhase',files=[build(n,r) for r in files],buildActionMask='2147483647',runOnlyForDeploymentPostprocessing='0') for typ,files in [('Sources',src),('Frameworks',[]),('Resources',res+([icon] if i==0 else [fixture] if i==2 else []))]]
    deps=[]
    if not i:
        phases.append(item('embed','PBXCopyFilesBuildPhase',name='Embed App Extensions',dstPath='',dstSubfolderSpec='13',buildActionMask='2147483647',runOnlyForDeploymentPostprocessing='0',files=[build(n,products[1],settings=dict(ATTRIBUTES=['RemoveHeadersOnCopy']))]))
        proxy=item('proxy','PBXContainerItemProxy',containerPortal=uid('project'),proxyType='1',remoteGlobalIDString=uid(names[1]),remoteInfo=names[1])
        deps.append(item('dep','PBXTargetDependency',target=uid(names[1]),targetProxy=proxy))
    args=dict(PRODUCT_NAME=n,PRODUCT_BUNDLE_IDENTIFIER=ids[i],GENERATE_INFOPLIST_FILE='YES',SKIP_INSTALL='NO' if not i else 'YES',LD_RUNPATH_SEARCH_PATHS='$(inherited) @executable_path/../Frameworks @executable_path/../../../../Frameworks')
    if i!=2:args['PRODUCT_MODULE_NAME']=['GridPulse','GridPulseWidget'][i]
    if i==0:args['ASSETCATALOG_COMPILER_APPICON_NAME']='AppIcon'
    if i!=2:args.update(INFOPLIST_FILE=['App','Widget'][i]+'/Info.plist',CODE_SIGN_ENTITLEMENTS='GridWave.entitlements',ENABLE_HARDENED_RUNTIME='YES',ENABLE_APP_SANDBOX='YES',ENABLE_OUTGOING_NETWORK_CONNECTIONS='YES')
    if i==2:args["SWIFT_ACTIVE_COMPILATION_CONDITIONS"]="WIDGET_TESTS"
    if i==1:args['APPLICATION_EXTENSION_API_ONLY']='YES'
    targets.append(item(n,'PBXNativeTarget',name=n,productName=n,productReference=products[i],productType='com.apple.product-type.'+['application','app-extension','bundle.unit-test'][i],buildPhases=phases,buildRules=[],dependencies=deps,buildConfigurationList=configs(n,args)))
pr=item('project','PBXProject',mainGroup=group('root',groups+[pg]),targets=targets,productRefGroup=pg,compatibilityVersion='Xcode 14.0',developmentRegion='en',knownRegions=['en','zh-Hans','Base'],projectDirPath='',projectRoot='',buildConfigurationList=configs('',dict(SDKROOT='macosx',GRIDWAVE_BUNDLE_ID='com.wenyugao.GridPulse',MACOSX_DEPLOYMENT_TARGET='14.0',SWIFT_VERSION='5.0',CODE_SIGN_STYLE='Manual',CODE_SIGN_IDENTITY='Apple Development',DEVELOPMENT_TEAM='MFT37D6L3R',MARKETING_VERSION='1.0.0',CURRENT_PROJECT_VERSION='10',CLANG_ENABLE_MODULES='YES',ENABLE_USER_SCRIPT_SANDBOXING='YES')))
(P/'project.pbxproj').write_bytes(plistlib.dumps(dict(archiveVersion='1',classes={},objectVersion='56',objects=objects,rootObject=pr)))
def reference(i):
    return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{targets[i]}" BuildableName="{names[i]}.{["app","appex","xctest"][i]}" BlueprintName="{names[i]}" ReferencedContainer="container:GridWave.xcodeproj"/>'
(P/'xcshareddata/xcschemes/GridWave.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme version="1.7"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{reference(0)}</BuildActionEntry>
<BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">{reference(2)}</BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO">{reference(2)}</TestableReference></Testables></TestAction>
<LaunchAction buildConfiguration="Debug"><BuildableProductRunnable runnableDebuggingMode="0">{reference(0)}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release"><BuildableProductRunnable runnableDebuggingMode="0">{reference(0)}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release"/></Scheme>''')
for path,obj in [('GridWave.entitlements',{'com.apple.security.app-sandbox':True,'com.apple.security.network.client':True,'com.apple.security.application-groups':['$(DEVELOPMENT_TEAM).com.wenyugao.GridPulse']}),('Widget/Info.plist',dict(CFBundleDisplayName='GridWave',NSExtension=dict(NSExtensionPointIdentifier='com.apple.widgetkit-extension'))),('App/Info.plist',dict(CFBundleDisplayName='GridWave',LSApplicationCategoryType='public.app-category.utilities',CFBundleURLTypes=[dict(CFBundleURLName=ids[0],CFBundleURLSchemes=['gridwave','gridpulse'])]))]:
    Path(path).write_bytes(plistlib.dumps(obj))

