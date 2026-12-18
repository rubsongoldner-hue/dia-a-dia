#!/usr/bin/env python3
"""Liga o widget do Dia a Dia ao projeto do iPhone (app-ios/ios), sem precisar abrir o Xcode.

Uso:  python3 app-ios/widget/instalar-widget.py

Precisa do arquivo app-ios/widget/config.local.json (fica só no seu Mac, fora do GitHub):
    { "url": "https://script.google.com/macros/s/.../exec", "key": "<chave de 24 letras>" }
É o mesmo "código de conexão" do app (Painel > Ajustes > Google Drive > Copiar código), separado em url e key.

Pode rodar quantas vezes quiser: se o widget já estiver no projeto, só atualiza os arquivos.
"""
import json, os, re, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
APP_IOS = os.path.dirname(HERE)
PROJ_DIR = os.path.join(APP_IOS, 'ios', 'App')
PBX = os.path.join(PROJ_DIR, 'App.xcodeproj', 'project.pbxproj')
WDIR = os.path.join(PROJ_DIR, 'DiaADiaWidget')
BUNDLE = 'com.rubsongoldner.diaadia.DiaADiaWidget'

cfg_path = os.path.join(HERE, 'config.local.json')
if not os.path.exists(cfg_path):
    sys.exit('Falta app-ios/widget/config.local.json com "url" e "key" do script do Drive.')
cfg = json.load(open(cfg_path, encoding='utf-8'))
if not re.match(r'^https://script\.google\.com/\S+/exec$', cfg.get('url', '')) or not re.match(r'^[0-9a-f]{24}$', cfg.get('key', '')):
    sys.exit('config.local.json inválido: precisa de "url" terminando em /exec e "key" com 24 letras/números.')

# 1. Arquivos do widget
os.makedirs(WDIR, exist_ok=True)
shutil.copy(os.path.join(HERE, 'DiaADiaWidget.swift'), os.path.join(WDIR, 'DiaADiaWidget.swift'))
with open(os.path.join(WDIR, 'Config.swift'), 'w', encoding='utf-8') as f:
    f.write('// Gerado por instalar-widget.py. Não vai para o GitHub.\n'
            'enum DiaADiaConfig {\n'
            f'    static let scriptURL = {json.dumps(cfg["url"])}\n'
            f'    static let key = {json.dumps(cfg["key"])}\n'
            '}\n')
with open(os.path.join(WDIR, 'Info.plist'), 'w', encoding='utf-8') as f:
    f.write('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>$(DEVELOPMENT_LANGUAGE)</string>
	<key>CFBundleDisplayName</key><string>Dia a Dia</string>
	<key>CFBundleExecutable</key><string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key><string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key><string>$(PRODUCT_BUNDLE_PACKAGE_TYPE)</string>
	<key>CFBundleShortVersionString</key><string>$(MARKETING_VERSION)</string>
	<key>CFBundleVersion</key><string>$(CURRENT_PROJECT_VERSION)</string>
	<key>NSExtension</key>
	<dict>
		<key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string>
	</dict>
</dict>
</plist>
''')

# 2. Projeto do Xcode
pbx = open(PBX, encoding='utf-8').read()
if 'DiaADiaWidget.appex' in pbx:
    print('Widget já estava no projeto; arquivos atualizados.')
    sys.exit(0)

def ids(n):
    import hashlib
    return [hashlib.md5(f'diaadia-widget-{i}'.encode()).hexdigest()[:24].upper() for i in range(n)]
(F_APPEX, F_SWIFT, F_CONFIG, F_PLIST, B_SWIFT, B_CONFIG, B_EMBED, G_WIDGET, P_SRC, P_FW, P_RES, P_EMBED,
 T_WIDGET, PROXY, DEP, C_DEBUG, C_RELEASE, C_LIST) = ids(18)

APP_TARGET = re.search(r'(\w{24}) /\* App \*/ = \{\s*isa = PBXNativeTarget;', pbx).group(1)
PROJECT = re.search(r'(\w{24}) /\* Project object \*/', pbx).group(1)
MAIN_GROUP = re.search(r'mainGroup = (\w{24});', pbx).group(1)
PRODUCTS = re.search(r'productRefGroup = (\w{24})', pbx).group(1)

def add_section(name, text):
    global pbx
    end = f'/* End {name} section */'
    if end in pbx:
        pbx = pbx.replace(end, text + end, 1)
    else:
        pbx = pbx.replace('/* Begin PBXFileReference section */', f'/* Begin {name} section */\n{text}/* End {name} section */\n\n/* Begin PBXFileReference section */', 1)

add_section('PBXBuildFile',
    f'\t\t{B_SWIFT} /* DiaADiaWidget.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {F_SWIFT} /* DiaADiaWidget.swift */; }};\n'
    f'\t\t{B_CONFIG} /* Config.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {F_CONFIG} /* Config.swift */; }};\n'
    f'\t\t{B_EMBED} /* DiaADiaWidget.appex in Embed Foundation Extensions */ = {{isa = PBXBuildFile; fileRef = {F_APPEX} /* DiaADiaWidget.appex */; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};\n')
add_section('PBXFileReference',
    f'\t\t{F_APPEX} /* DiaADiaWidget.appex */ = {{isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = DiaADiaWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; }};\n'
    f'\t\t{F_SWIFT} /* DiaADiaWidget.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = DiaADiaWidget.swift; sourceTree = "<group>"; }};\n'
    f'\t\t{F_CONFIG} /* Config.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = Config.swift; sourceTree = "<group>"; }};\n'
    f'\t\t{F_PLIST} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};\n')
add_section('PBXContainerItemProxy',
    f'\t\t{PROXY} /* PBXContainerItemProxy */ = {{\n\t\t\tisa = PBXContainerItemProxy;\n\t\t\tcontainerPortal = {PROJECT} /* Project object */;\n'
    f'\t\t\tproxyType = 1;\n\t\t\tremoteGlobalIDString = {T_WIDGET};\n\t\t\tremoteInfo = DiaADiaWidget;\n\t\t}};\n')
add_section('PBXCopyFilesBuildPhase',
    f'\t\t{P_EMBED} /* Embed Foundation Extensions */ = {{\n\t\t\tisa = PBXCopyFilesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tdstPath = "";\n'
    f'\t\t\tdstSubfolderSpec = 13;\n\t\t\tfiles = (\n\t\t\t\t{B_EMBED} /* DiaADiaWidget.appex in Embed Foundation Extensions */,\n\t\t\t);\n'
    f'\t\t\tname = "Embed Foundation Extensions";\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t}};\n')
add_section('PBXFrameworksBuildPhase',
    f'\t\t{P_FW} /* Frameworks */ = {{\n\t\t\tisa = PBXFrameworksBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t}};\n')
add_section('PBXResourcesBuildPhase',
    f'\t\t{P_RES} /* Resources */ = {{\n\t\t\tisa = PBXResourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t}};\n')
add_section('PBXSourcesBuildPhase',
    f'\t\t{P_SRC} /* Sources */ = {{\n\t\t\tisa = PBXSourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = (\n'
    f'\t\t\t\t{B_SWIFT} /* DiaADiaWidget.swift in Sources */,\n\t\t\t\t{B_CONFIG} /* Config.swift in Sources */,\n\t\t\t);\n\t\t\trunOnlyForDeploymentPostprocessing = 0;\n\t\t}};\n')
add_section('PBXTargetDependency',
    f'\t\t{DEP} /* PBXTargetDependency */ = {{\n\t\t\tisa = PBXTargetDependency;\n\t\t\ttarget = {T_WIDGET} /* DiaADiaWidget */;\n\t\t\ttargetProxy = {PROXY} /* PBXContainerItemProxy */;\n\t\t}};\n')
add_section('PBXGroup',
    f'\t\t{G_WIDGET} /* DiaADiaWidget */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n\t\t\t\t{F_SWIFT} /* DiaADiaWidget.swift */,\n'
    f'\t\t\t\t{F_CONFIG} /* Config.swift */,\n\t\t\t\t{F_PLIST} /* Info.plist */,\n\t\t\t);\n\t\t\tpath = DiaADiaWidget;\n\t\t\tsourceTree = "<group>";\n\t\t}};\n')
add_section('PBXNativeTarget',
    f'\t\t{T_WIDGET} /* DiaADiaWidget */ = {{\n\t\t\tisa = PBXNativeTarget;\n\t\t\tbuildConfigurationList = {C_LIST} /* Build configuration list for PBXNativeTarget "DiaADiaWidget" */;\n'
    f'\t\t\tbuildPhases = (\n\t\t\t\t{P_SRC} /* Sources */,\n\t\t\t\t{P_FW} /* Frameworks */,\n\t\t\t\t{P_RES} /* Resources */,\n\t\t\t);\n'
    f'\t\t\tbuildRules = (\n\t\t\t);\n\t\t\tdependencies = (\n\t\t\t);\n\t\t\tname = DiaADiaWidget;\n\t\t\tproductName = DiaADiaWidget;\n'
    f'\t\t\tproductReference = {F_APPEX} /* DiaADiaWidget.appex */;\n\t\t\tproductType = "com.apple.product-type.app-extension";\n\t\t}};\n')

def wconf(cid, name, extra):
    return (f'\t\t{cid} /* {name} */ = {{\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {{\n'
            '\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = "";\n'
            '\t\t\t\tCODE_SIGN_STYLE = Automatic;\n'
            '\t\t\t\tCURRENT_PROJECT_VERSION = 1;\n'
            '\t\t\t\tINFOPLIST_FILE = DiaADiaWidget/Info.plist;\n'
            '\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 17.0;\n'
            '\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (\n\t\t\t\t\t"$(inherited)",\n\t\t\t\t\t"@executable_path/Frameworks",\n\t\t\t\t\t"@executable_path/../../Frameworks",\n\t\t\t\t);\n'
            '\t\t\t\tMARKETING_VERSION = 1.0;\n'
            f'\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = {BUNDLE};\n'
            '\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";\n'
            '\t\t\t\tSKIP_INSTALL = YES;\n'
            '\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;\n'
            '\t\t\t\tSWIFT_VERSION = 5.0;\n'
            '\t\t\t\tTARGETED_DEVICE_FAMILY = "1,2";\n'
            f'{extra}\t\t\t}};\n\t\t\tname = {name};\n\t\t}};\n')
add_section('XCBuildConfiguration',
    wconf(C_DEBUG, 'Debug', '\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;\n') + wconf(C_RELEASE, 'Release', ''))
add_section('XCConfigurationList',
    f'\t\t{C_LIST} /* Build configuration list for PBXNativeTarget "DiaADiaWidget" */ = {{\n\t\t\tisa = XCConfigurationList;\n\t\t\tbuildConfigurations = (\n'
    f'\t\t\t\t{C_DEBUG} /* Debug */,\n\t\t\t\t{C_RELEASE} /* Release */,\n\t\t\t);\n\t\t\tdefaultConfigurationIsVisible = 0;\n\t\t\tdefaultConfigurationName = Release;\n\t\t}};\n')

def patch_list(owner_regex, key, entry):
    """Acrescenta `entry` à lista `key = ( ... );` dentro do bloco que casa com owner_regex."""
    global pbx
    m = re.search(owner_regex, pbx)
    start = m.end()
    lm = re.compile(key + r' = \(\n').search(pbx, start)
    pos = lm.end()
    pbx = pbx[:pos] + entry + pbx[pos:]

# grupo principal, produtos, alvos do projeto e alvo App (embutir + dependência)
patch_list(MAIN_GROUP + r' (/\*[^*]*\*/ )?= \{', 'children', f'\t\t\t\t{G_WIDGET} /* DiaADiaWidget */,\n')
patch_list(PRODUCTS + r' /\* Products \*/ = \{', 'children', f'\t\t\t\t{F_APPEX} /* DiaADiaWidget.appex */,\n')
patch_list(PROJECT + r' /\* Project object \*/ = \{', 'targets', f'\t\t\t\t{T_WIDGET} /* DiaADiaWidget */,\n')
patch_list(APP_TARGET + r' /\* App \*/ = \{\s*isa = PBXNativeTarget;', 'buildPhases', f'\t\t\t\t{P_EMBED} /* Embed Foundation Extensions */,\n')
patch_list(APP_TARGET + r' /\* App \*/ = \{\s*isa = PBXNativeTarget;', 'dependencies', f'\t\t\t\t{DEP} /* PBXTargetDependency */,\n')

shutil.copy(PBX, PBX + '.antes-do-widget')
open(PBX, 'w', encoding='utf-8').write(pbx)
print('Widget adicionado ao projeto. Cópia do projeto anterior: project.pbxproj.antes-do-widget')
