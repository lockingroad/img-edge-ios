"""Generate a portable Xcode project without requiring Xcode on Linux."""
from pathlib import Path
import hashlib

root = Path(__file__).parent
project = root / 'img-edge-ios.xcodeproj' / 'project.pbxproj'

def uid(key):
    return hashlib.sha1(key.encode()).hexdigest()[:24].upper()

files = {
    'App': ['ImgEdgeApp.swift', 'ContentView.swift', 'InteractiveImage.swift'],
    'Core': ['FeatureCatalog.swift', 'ImageEngine.swift', 'LocalAlgorithms.swift'],
    'Resources': ['img_sample_portrait.jpg', 'img_sample_fullbody.jpg', 'img_sample_night.jpg', 'img_sample_scene.jpg', 'Info.plist'],
    'Tests': ['CatalogTests.swift'],
    'UITests': ['ImgEdgeUITests.swift'],
}
all_files = [(directory, name) for directory, names in files.items() for name in names]
for directory, name in all_files:
    assert (root / directory / name).exists(), f'Missing {directory}/{name}'

lines = ['// !$*UTF8*$!', '{', '\tarchiveVersion = 1;', '\tclasses = {};', '\tobjectVersion = 56;', '\tobjects = {']

def obj(key, body):
    lines.append(f'\t\t{uid(key)} /* {key} */ = {{ {body} }};')

def ref(key, comment=None):
    return f'{uid(key)} /* {comment or key} */'

for directory, name in all_files:
    typ = 'sourcecode.swift' if name.endswith('.swift') else 'image.jpeg' if name.endswith('.jpg') else 'text.plist.xml'
    obj(f'file-{directory}-{name}', f'isa = PBXFileReference; lastKnownFileType = {typ}; path = {name}; sourceTree = "<group>";')
    if name != 'Info.plist':
        obj(f'build-{directory}-{name}', f'isa = PBXBuildFile; fileRef = {ref(f"file-{directory}-{name}", name)};')
for target in ('ImgEdge.app', 'ImgEdgeTests.xctest', 'ImgEdgeUITests.xctest'):
    kind = 'wrapper.application' if target.endswith('.app') else 'wrapper.cfbundle'
    obj(f'product-{target}', f'isa = PBXFileReference; explicitFileType = {kind}; includeInIndex = 0; path = {target}; sourceTree = BUILT_PRODUCTS_DIR;')

for directory, names in files.items():
    children = ', '.join(ref(f'file-{directory}-{n}', n) for n in names)
    obj(f'group-{directory}', f'isa = PBXGroup; children = ({children}); path = {directory}; sourceTree = "<group>";')
obj('group-products', 'isa = PBXGroup; children = (' + ', '.join(ref(f'product-{t}', t) for t in ('ImgEdge.app', 'ImgEdgeTests.xctest', 'ImgEdgeUITests.xctest')) + '); name = Products; sourceTree = "<group>";')
obj('group-root', 'isa = PBXGroup; children = (' + ', '.join(ref(f'group-{n}', n) for n in (*files, 'products')) + '); sourceTree = "<group>";')

specs = {
    'app': ('ImgEdge', ['App', 'Core'], ['Resources'], 'ImgEdge.app', 'com.apple.product-type.application'),
    'unit': ('ImgEdgeTests', ['Tests'], [], 'ImgEdgeTests.xctest', 'com.apple.product-type.bundle.unit-test'),
    'ui': ('ImgEdgeUITests', ['UITests'], [], 'ImgEdgeUITests.xctest', 'com.apple.product-type.bundle.ui-testing'),
}
for tag, (name, src_dirs, res_dirs, product, product_type) in specs.items():
    sources = [ref(f'build-{d}-{n}', n) for d in src_dirs for n in files[d] if n.endswith('.swift')]
    resources = [ref(f'build-{d}-{n}', n) for d in res_dirs for n in files[d] if n.endswith('.jpg')]
    obj(f'{tag}-sources', f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ({", ".join(sources)}); runOnlyForDeploymentPostprocessing = 0;')
    obj(f'{tag}-resources', f'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ({", ".join(resources)}); runOnlyForDeploymentPostprocessing = 0;')
    obj(f'{tag}-frameworks', 'isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
    depends = '' if tag == 'app' else f'dependencies = ({ref(f"dependency-{tag}")});'
    obj(f'target-{tag}', f'isa = PBXNativeTarget; buildConfigurationList = {ref(f"configlist-{tag}")}; buildPhases = ({ref(f"{tag}-sources")}, {ref(f"{tag}-frameworks")}, {ref(f"{tag}-resources")}); buildRules = (); {depends} name = {name}; productName = {name}; productReference = {ref(f"product-{product}", product)}; productType = "{product_type}";')
    if tag != 'app':
        obj(f'proxy-{tag}', f'isa = PBXContainerItemProxy; containerPortal = {ref("project")}; proxyType = 1; remoteGlobalIDString = {uid("target-app")}; remoteInfo = ImgEdge;')
        obj(f'dependency-{tag}', f'isa = PBXTargetDependency; target = {ref("target-app")}; targetProxy = {ref(f"proxy-{tag}")};')

project_configs = ' '.join(f'{ref(f"project-{mode}", mode)};' for mode in ('Debug', 'Release'))
obj('project', f'isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = YES; LastUpgradeCheck = 1500; TargetAttributes = {{ {uid("target-app")} = {{ CreatedOnToolsVersion = 15.0; }}; {uid("target-unit")} = {{ CreatedOnToolsVersion = 15.0; TestTargetID = {uid("target-app")}; }}; {uid("target-ui")} = {{ CreatedOnToolsVersion = 15.0; TestTargetID = {uid("target-app")}; }}; }}; }}; buildConfigurationList = {ref("configlist-project")}; compatibilityVersion = "Xcode 14.0"; developmentRegion = zh-Hans; hasScannedForEncodings = 0; knownRegions = (zh-Hans, en, Base); mainGroup = {ref("group-root")}; productRefGroup = {ref("group-products")}; projectDirPath = ""; projectRoot = ""; targets = ({", ".join(ref(f"target-{t}") for t in specs)});')
for mode in ('Debug', 'Release'):
    obj(f'project-{mode}', f'isa = XCBuildConfiguration; buildSettings = {{ CLANG_ENABLE_MODULES = YES; IPHONEOS_DEPLOYMENT_TARGET = 17.0; SDKROOT = iphoneos; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = "1,2"; }}; name = {mode};')
obj('configlist-project', f'isa = XCConfigurationList; buildConfigurations = ({", ".join(ref(f"project-{m}", m) for m in ("Debug", "Release"))}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
for tag, (name, _, _, _, _) in specs.items():
    for mode in ('Debug', 'Release'):
        bundle_id = 'com.lockingroad.imgedge' + ('' if tag == 'app' else f'.{tag}tests')
        settings = f'PRODUCT_NAME = "$(TARGET_NAME)"; PRODUCT_BUNDLE_IDENTIFIER = {bundle_id}; GENERATE_INFOPLIST_FILE = YES; SWIFT_VERSION = 5.0; IPHONEOS_DEPLOYMENT_TARGET = 17.0; TARGETED_DEVICE_FAMILY = "1,2"; CODE_SIGN_STYLE = Automatic;'
        if tag == 'app':
            settings += ' INFOPLIST_FILE = Resources/Info.plist; GENERATE_INFOPLIST_FILE = NO; ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;'
        elif tag == 'unit':
            settings += ' TEST_HOST = "$(BUILT_PRODUCTS_DIR)/ImgEdge.app/ImgEdge"; BUNDLE_LOADER = "$(TEST_HOST)";'
        else:
            settings += f' TEST_TARGET_NAME = ImgEdge;'
        if mode == 'Debug':
            settings += ' SWIFT_OPTIMIZATION_LEVEL = "-Onone";'
            if tag == 'app':
                settings += ' ENABLE_TESTABILITY = YES;'
        obj(f'{tag}-{mode}', f'isa = XCBuildConfiguration; buildSettings = {{ {settings} }}; name = {mode};')
    obj(f'configlist-{tag}', f'isa = XCConfigurationList; buildConfigurations = ({", ".join(ref(f"{tag}-{m}", m) for m in ("Debug", "Release"))}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
lines += ['\t};', f'\trootObject = {ref("project")};', '}']
project.write_text('\n'.join(lines) + '\n')
print(project)
