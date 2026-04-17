#!/usr/bin/env python3
"""
generate_xcodeproj.py  –  Writes HatchBLEGUI.xcodeproj/project.pbxproj
Run from the project root:  python3 generate_xcodeproj.py
"""
import hashlib, os

# ── Deterministic 24-char hex UUID factory ─────────────────────────────────────
def uid(seed: str) -> str:
    return hashlib.sha256(seed.encode()).hexdigest()[:24].upper()

# ── File lists ─────────────────────────────────────────────────────────────────
APP_SWIFT = [
    "HatchBLEGUI/App/HatchBLEGUIApp.swift",
    "HatchBLEGUI/BLE/CommandQueue.swift",
    "HatchBLEGUI/BLE/ConnectionState.swift",
    "HatchBLEGUI/BLE/HatchBLEManager.swift",
    "HatchBLEGUI/BLE/History/ConnectionHistory.swift",
    "HatchBLEGUI/BLE/OTAUpdateManager.swift",
    "HatchBLEGUI/BLE/WifiProvisioningManager.swift",
    "HatchBLEGUI/Logging/BLELogger.swift",
    "HatchBLEGUI/Logging/LogEntry.swift",
    "HatchBLEGUI/Models/HatchDevice.swift",
    "HatchBLEGUI/Simulator/MockCBPeripheral.swift",
    "HatchBLEGUI/Simulator/SimulatedDevice.swift",
    "HatchBLEGUI/Simulator/SimulatorBLEManager.swift",
    "HatchBLEGUI/Simulator/SimulatorEngine.swift",
    "HatchBLEGUI/Views/DeviceDetailView.swift",
    "HatchBLEGUI/Views/DeviceListSidebarView.swift",
    "HatchBLEGUI/Views/DevicesWindowView.swift",
    "HatchBLEGUI/Views/LogWindowView.swift",
    "HatchBLEGUI/Views/Preferences/PreferencesView.swift",
    "HatchBLEGUI/Views/Previews.swift",
    "HatchBLEGUI/Views/SignalStrengthView.swift",
    "HatchBLEGUI/Views/SimulatorControlView.swift",
]

TEST_SWIFT = [
    "HatchBLEGUITests/BLELoggerTests.swift",
    "HatchBLEGUITests/ConnectionHistoryTests.swift",
    "HatchBLEGUITests/ConnectionStateTests.swift",
    "HatchBLEGUITests/HatchDeviceTests.swift",
    "HatchBLEGUITests/RSSISampleTests.swift",
]

# ── Stable object IDs ──────────────────────────────────────────────────────────
PROJECT_ID          = uid("PBXProject")
MAIN_TARGET_ID      = uid("MainTarget")
TEST_TARGET_ID      = uid("TestTarget")
MAIN_SOURCES_ID     = uid("MainSourcesBuildPhase")
MAIN_RESOURCES_ID   = uid("MainResourcesBuildPhase")
MAIN_FRAMEWORKS_ID  = uid("MainFrameworksBuildPhase")
TEST_SOURCES_ID     = uid("TestSourcesBuildPhase")
TEST_FRAMEWORKS_ID  = uid("TestFrameworksBuildPhase")

PROJ_DEBUG_ID       = uid("ProjDebugConfig")
PROJ_RELEASE_ID     = uid("ProjReleaseConfig")
PROJ_CFGLIST_ID     = uid("ProjConfigList")
APP_DEBUG_ID        = uid("AppDebugConfig")
APP_RELEASE_ID      = uid("AppReleaseConfig")
APP_CFGLIST_ID      = uid("AppConfigList")
TEST_DEBUG_ID       = uid("TestDebugConfig")
TEST_RELEASE_ID     = uid("TestReleaseConfig")
TEST_CFGLIST_ID     = uid("TestConfigList")

FW_CB_REF           = uid("fw_CoreBluetooth_ref")
FW_CHARTS_REF       = uid("fw_Charts_ref")
FW_CB_BF_APP        = uid("fw_CoreBluetooth_bf_app")
FW_CHARTS_BF_APP    = uid("fw_Charts_bf_app")
FW_CB_BF_TEST       = uid("fw_CoreBluetooth_bf_test")
FW_CHARTS_BF_TEST   = uid("fw_Charts_bf_test")

APP_PRODUCT_ID      = uid("AppProduct")
TEST_PRODUCT_ID     = uid("TestProduct")

ROOT_GROUP          = uid("RootGroup")
PRODUCTS_GROUP      = uid("ProductsGroup")
FW_GROUP            = uid("FrameworksGroup")
APP_GROUP           = uid("AppFolderGroup")
TEST_GROUP          = uid("TestFolderGroup")
GRP_APP             = uid("grp_App")
GRP_BLE             = uid("grp_BLE")
GRP_BLE_HIST        = uid("grp_BLE_History")
GRP_LOGGING         = uid("grp_Logging")
GRP_MODELS          = uid("grp_Models")
GRP_SIM             = uid("grp_Simulator")
GRP_VIEWS           = uid("grp_Views")
GRP_PREFS           = uid("grp_Views_Prefs")

TEST_DEP_ID         = uid("TestDependency")
TEST_DEP_PROXY_ID   = uid("TestDependencyProxy")

ASSETS_REF          = uid("ref_Assets_xcassets")
ASSETS_BF           = uid("bf_Assets_xcassets")
PLIST_REF           = uid("ref_Info_plist")
ENTITLEMENTS_REF    = uid("ref_Entitlements")

def ref(path):   return uid(f"ref_{path}")
def bf(path, t): return uid(f"bf_{t}_{path}")
def name(path):  return os.path.basename(path)

# ── Write helper ───────────────────────────────────────────────────────────────
out = []
def w(s): out.append(s)

def generate():
    out.clear()

    w("// !$*UTF8*$!")
    w("{")
    w("\tarchiveVersion = 1;")
    w("\tclasses = {")
    w("\t};")
    w("\tobjectVersion = 56;")
    w("\tobjects = {")

    # ── PBXBuildFile ───────────────────────────────────────────────────────────
    w("")
    w("/* Begin PBXBuildFile section */")
    for p in APP_SWIFT:
        w(f"\t\t{bf(p,'app')} /* {name(p)} in Sources */ = "
          f"{{isa = PBXBuildFile; fileRef = {ref(p)} /* {name(p)} */; }};")
    w(f"\t\t{ASSETS_BF} /* Assets.xcassets in Resources */ = "
      f"{{isa = PBXBuildFile; fileRef = {ASSETS_REF} /* Assets.xcassets */; }};")
    for p in TEST_SWIFT:
        w(f"\t\t{bf(p,'test')} /* {name(p)} in Sources */ = "
          f"{{isa = PBXBuildFile; fileRef = {ref(p)} /* {name(p)} */; }};")
    w(f"\t\t{FW_CB_BF_APP} /* CoreBluetooth.framework in Frameworks */ = "
      f"{{isa = PBXBuildFile; fileRef = {FW_CB_REF} /* CoreBluetooth.framework */; }};")
    w(f"\t\t{FW_CHARTS_BF_APP} /* Charts.framework in Frameworks */ = "
      f"{{isa = PBXBuildFile; fileRef = {FW_CHARTS_REF} /* Charts.framework */; }};")
    w(f"\t\t{FW_CB_BF_TEST} /* CoreBluetooth.framework in Test Frameworks */ = "
      f"{{isa = PBXBuildFile; fileRef = {FW_CB_REF} /* CoreBluetooth.framework */; }};")
    w(f"\t\t{FW_CHARTS_BF_TEST} /* Charts.framework in Test Frameworks */ = "
      f"{{isa = PBXBuildFile; fileRef = {FW_CHARTS_REF} /* Charts.framework */; }};")
    w("/* End PBXBuildFile section */")

    # ── PBXFileReference ───────────────────────────────────────────────────────
    w("")
    w("/* Begin PBXFileReference section */")
    for p in APP_SWIFT + TEST_SWIFT:
        w(f"\t\t{ref(p)} /* {name(p)} */ = "
          f"{{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; "
          f"path = {name(p)}; sourceTree = \"<group>\"; }};")
    w(f"\t\t{ASSETS_REF} /* Assets.xcassets */ = "
      f"{{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; "
      f"path = Assets.xcassets; sourceTree = \"<group>\"; }};")
    w(f"\t\t{PLIST_REF} /* Info.plist */ = "
      f"{{isa = PBXFileReference; lastKnownFileType = text.plist.xml; "
      f"path = Info.plist; sourceTree = \"<group>\"; }};")
    w(f"\t\t{ENTITLEMENTS_REF} /* HatchBLEGUI.entitlements */ = "
      f"{{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; "
      f"path = HatchBLEGUI.entitlements; sourceTree = \"<group>\"; }};")
    w(f"\t\t{FW_CB_REF} /* CoreBluetooth.framework */ = "
      f"{{isa = PBXFileReference; lastKnownFileType = wrapper.framework; "
      f"name = CoreBluetooth.framework; "
      f"path = System/Library/Frameworks/CoreBluetooth.framework; "
      f"sourceTree = SDKROOT; }};")
    w(f"\t\t{FW_CHARTS_REF} /* Charts.framework */ = "
      f"{{isa = PBXFileReference; lastKnownFileType = wrapper.framework; "
      f"name = Charts.framework; "
      f"path = System/Library/Frameworks/Charts.framework; "
      f"sourceTree = SDKROOT; }};")
    w(f"\t\t{APP_PRODUCT_ID} /* HatchBLEGUI.app */ = "
      f"{{isa = PBXFileReference; explicitFileType = wrapper.application; "
      f"includeInIndex = 0; path = HatchBLEGUI.app; sourceTree = BUILT_PRODUCTS_DIR; }};")
    w(f"\t\t{TEST_PRODUCT_ID} /* HatchBLEGUITests.xctest */ = "
      f"{{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; "
      f"includeInIndex = 0; path = HatchBLEGUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};")
    w("/* End PBXFileReference section */")

    # ── PBXFrameworksBuildPhase ────────────────────────────────────────────────
    w("")
    w("/* Begin PBXFrameworksBuildPhase section */")
    w(f"\t\t{MAIN_FRAMEWORKS_ID} /* Frameworks */ = {{")
    w(f"\t\t\tisa = PBXFrameworksBuildPhase;")
    w(f"\t\t\tbuildActionMask = 2147483647;")
    w(f"\t\t\tfiles = (")
    w(f"\t\t\t\t{FW_CB_BF_APP} /* CoreBluetooth.framework in Frameworks */,")
    w(f"\t\t\t\t{FW_CHARTS_BF_APP} /* Charts.framework in Frameworks */,")
    w(f"\t\t\t);")
    w(f"\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w(f"\t\t}};")
    w(f"\t\t{TEST_FRAMEWORKS_ID} /* Frameworks (test) */ = {{")
    w(f"\t\t\tisa = PBXFrameworksBuildPhase;")
    w(f"\t\t\tbuildActionMask = 2147483647;")
    w(f"\t\t\tfiles = (")
    w(f"\t\t\t\t{FW_CB_BF_TEST} /* CoreBluetooth.framework in Test Frameworks */,")
    w(f"\t\t\t\t{FW_CHARTS_BF_TEST} /* Charts.framework in Test Frameworks */,")
    w(f"\t\t\t);")
    w(f"\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w(f"\t\t}};")
    w("/* End PBXFrameworksBuildPhase section */")

    # ── PBXGroup ───────────────────────────────────────────────────────────────
    w("")
    w("/* Begin PBXGroup section */")

    # Root
    w(f"\t\t{ROOT_GROUP} = {{")
    w(f"\t\t\tisa = PBXGroup;")
    w(f"\t\t\tchildren = (")
    w(f"\t\t\t\t{APP_GROUP} /* HatchBLEGUI */,")
    w(f"\t\t\t\t{TEST_GROUP} /* HatchBLEGUITests */,")
    w(f"\t\t\t\t{FW_GROUP} /* Frameworks */,")
    w(f"\t\t\t\t{PRODUCTS_GROUP} /* Products */,")
    w(f"\t\t\t);")
    w(f"\t\t\tsourceTree = \"<group>\";")
    w(f"\t\t}};")

    # Products
    w(f"\t\t{PRODUCTS_GROUP} /* Products */ = {{")
    w(f"\t\t\tisa = PBXGroup;")
    w(f"\t\t\tchildren = (")
    w(f"\t\t\t\t{APP_PRODUCT_ID} /* HatchBLEGUI.app */,")
    w(f"\t\t\t\t{TEST_PRODUCT_ID} /* HatchBLEGUITests.xctest */,")
    w(f"\t\t\t);")
    w(f"\t\t\tname = Products;")
    w(f"\t\t\tsourceTree = \"<group>\";")
    w(f"\t\t}};")

    # Frameworks
    w(f"\t\t{FW_GROUP} /* Frameworks */ = {{")
    w(f"\t\t\tisa = PBXGroup;")
    w(f"\t\t\tchildren = (")
    w(f"\t\t\t\t{FW_CB_REF} /* CoreBluetooth.framework */,")
    w(f"\t\t\t\t{FW_CHARTS_REF} /* Charts.framework */,")
    w(f"\t\t\t);")
    w(f"\t\t\tname = Frameworks;")
    w(f"\t\t\tsourceTree = \"<group>\";")
    w(f"\t\t}};")

    # HatchBLEGUI top-level
    w(f"\t\t{APP_GROUP} /* HatchBLEGUI */ = {{")
    w(f"\t\t\tisa = PBXGroup;")
    w(f"\t\t\tchildren = (")
    w(f"\t\t\t\t{GRP_APP} /* App */,")
    w(f"\t\t\t\t{GRP_BLE} /* BLE */,")
    w(f"\t\t\t\t{GRP_LOGGING} /* Logging */,")
    w(f"\t\t\t\t{GRP_MODELS} /* Models */,")
    w(f"\t\t\t\t{GRP_SIM} /* Simulator */,")
    w(f"\t\t\t\t{GRP_VIEWS} /* Views */,")
    w(f"\t\t\t\t{ASSETS_REF} /* Assets.xcassets */,")
    w(f"\t\t\t);")
    w(f"\t\t\tpath = HatchBLEGUI;")
    w(f"\t\t\tsourceTree = \"<group>\";")
    w(f"\t\t}};")

    def subgroup(gid, label, path, children_refs, extra=None):
        w(f"\t\t{gid} /* {label} */ = {{")
        w(f"\t\t\tisa = PBXGroup;")
        w(f"\t\t\tchildren = (")
        for p in children_refs:
            w(f"\t\t\t\t{ref(p)} /* {name(p)} */,")
        if extra:
            for eid, elabel in extra:
                w(f"\t\t\t\t{eid} /* {elabel} */,")
        w(f"\t\t\t);")
        w(f"\t\t\tpath = {path};")
        w(f"\t\t\tsourceTree = \"<group>\";")
        w(f"\t\t}};")

    app_dir = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/App/")]
    subgroup(GRP_APP, "App", "App", app_dir, [
        (PLIST_REF, "Info.plist"),
        (ENTITLEMENTS_REF, "HatchBLEGUI.entitlements"),
    ])

    ble_top = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/BLE/") and p.count("/") == 2]
    subgroup(GRP_BLE, "BLE", "BLE", ble_top, [(GRP_BLE_HIST, "History")])

    hist = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/BLE/History/")]
    subgroup(GRP_BLE_HIST, "History", "History", hist)

    logging = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/Logging/")]
    subgroup(GRP_LOGGING, "Logging", "Logging", logging)

    models = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/Models/")]
    subgroup(GRP_MODELS, "Models", "Models", models)

    sim = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/Simulator/")]
    subgroup(GRP_SIM, "Simulator", "Simulator", sim)

    views_top = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/Views/") and p.count("/") == 2]
    subgroup(GRP_VIEWS, "Views", "Views", views_top, [(GRP_PREFS, "Preferences")])

    prefs = [p for p in APP_SWIFT if p.startswith("HatchBLEGUI/Views/Preferences/")]
    subgroup(GRP_PREFS, "Preferences", "Preferences", prefs)

    # HatchBLEGUITests
    w(f"\t\t{TEST_GROUP} /* HatchBLEGUITests */ = {{")
    w(f"\t\t\tisa = PBXGroup;")
    w(f"\t\t\tchildren = (")
    for p in TEST_SWIFT:
        w(f"\t\t\t\t{ref(p)} /* {name(p)} */,")
    w(f"\t\t\t);")
    w(f"\t\t\tpath = HatchBLEGUITests;")
    w(f"\t\t\tsourceTree = \"<group>\";")
    w(f"\t\t}};")

    w("/* End PBXGroup section */")

    # ── PBXNativeTarget ────────────────────────────────────────────────────────
    w("")
    w("/* Begin PBXNativeTarget section */")
    w(f"\t\t{MAIN_TARGET_ID} /* HatchBLEGUI */ = {{")
    w(f"\t\t\tisa = PBXNativeTarget;")
    w(f"\t\t\tbuildConfigurationList = {APP_CFGLIST_ID};")
    w(f"\t\t\tbuildPhases = (")
    w(f"\t\t\t\t{MAIN_SOURCES_ID} /* Sources */,")
    w(f"\t\t\t\t{MAIN_FRAMEWORKS_ID} /* Frameworks */,")
    w(f"\t\t\t\t{MAIN_RESOURCES_ID} /* Resources */,")
    w(f"\t\t\t);")
    w(f"\t\t\tbuildRules = ();")
    w(f"\t\t\tdependencies = ();")
    w(f"\t\t\tname = HatchBLEGUI;")
    w(f"\t\t\tproductName = HatchBLEGUI;")
    w(f"\t\t\tproductReference = {APP_PRODUCT_ID} /* HatchBLEGUI.app */;")
    w(f"\t\t\tproductType = \"com.apple.product-type.application\";")
    w(f"\t\t}};")
    w(f"\t\t{TEST_TARGET_ID} /* HatchBLEGUITests */ = {{")
    w(f"\t\t\tisa = PBXNativeTarget;")
    w(f"\t\t\tbuildConfigurationList = {TEST_CFGLIST_ID};")
    w(f"\t\t\tbuildPhases = (")
    w(f"\t\t\t\t{TEST_SOURCES_ID} /* Sources */,")
    w(f"\t\t\t\t{TEST_FRAMEWORKS_ID} /* Frameworks */,")
    w(f"\t\t\t);")
    w(f"\t\t\tbuildRules = ();")
    w(f"\t\t\tdependencies = ({TEST_DEP_ID});")
    w(f"\t\t\tname = HatchBLEGUITests;")
    w(f"\t\t\tproductName = HatchBLEGUITests;")
    w(f"\t\t\tproductReference = {TEST_PRODUCT_ID} /* HatchBLEGUITests.xctest */;")
    w(f"\t\t\tproductType = \"com.apple.product-type.bundle.unit-test\";")
    w(f"\t\t}};")
    w("/* End PBXNativeTarget section */")

    # ── PBXProject ─────────────────────────────────────────────────────────────
    w("")
    w("/* Begin PBXProject section */")
    w(f"\t\t{PROJECT_ID} /* Project object */ = {{")
    w(f"\t\t\tisa = PBXProject;")
    w(f"\t\t\tattributes = {{")
    w(f"\t\t\t\tBuildIndependentTargetsInParallel = 1;")
    w(f"\t\t\t\tLastSwiftUpdateCheck = 1500;")
    w(f"\t\t\t\tLastUpgradeCheck = 1500;")
    w(f"\t\t\t\tTargetAttributes = {{")
    w(f"\t\t\t\t\t{MAIN_TARGET_ID} = {{CreatedOnToolsVersion = 15.0; }};")
    w(f"\t\t\t\t\t{TEST_TARGET_ID} = {{CreatedOnToolsVersion = 15.0; TestTargetID = {MAIN_TARGET_ID}; }};")
    w(f"\t\t\t\t}};")
    w(f"\t\t\t}};")
    w(f"\t\t\tbuildConfigurationList = {PROJ_CFGLIST_ID};")
    w(f"\t\t\tcompatibilityVersion = \"Xcode 14.0\";")
    w(f"\t\t\tdevelopmentRegion = en;")
    w(f"\t\t\thasScannedForEncodings = 0;")
    w(f"\t\t\tknownRegions = (en, Base);")
    w(f"\t\t\tmainGroup = {ROOT_GROUP};")
    w(f"\t\t\tproductRefGroup = {PRODUCTS_GROUP} /* Products */;")
    w(f"\t\t\tprojectDirPath = \"\";")
    w(f"\t\t\tprojectRoot = \"\";")
    w(f"\t\t\ttargets = ({MAIN_TARGET_ID}, {TEST_TARGET_ID});")
    w(f"\t\t}};")
    w("/* End PBXProject section */")

    # ── PBXContainerItemProxy ──────────────────────────────────────────────────
    w("")
    w("/* Begin PBXContainerItemProxy section */")
    w(f"\t\t{TEST_DEP_PROXY_ID} = {{")
    w(f"\t\t\tisa = PBXContainerItemProxy;")
    w(f"\t\t\tcontainerPortal = {PROJECT_ID};")
    w(f"\t\t\tproxyType = 1;")
    w(f"\t\t\tremoteGlobalIDString = {MAIN_TARGET_ID};")
    w(f"\t\t\tremoteInfo = HatchBLEGUI;")
    w(f"\t\t}};")
    w("/* End PBXContainerItemProxy section */")

    # ── PBXTargetDependency ────────────────────────────────────────────────────
    w("")
    w("/* Begin PBXTargetDependency section */")
    w(f"\t\t{TEST_DEP_ID} = {{")
    w(f"\t\t\tisa = PBXTargetDependency;")
    w(f"\t\t\ttarget = {MAIN_TARGET_ID};")
    w(f"\t\t\ttargetProxy = {TEST_DEP_PROXY_ID};")
    w(f"\t\t}};")
    w("/* End PBXTargetDependency section */")

    # ── PBXResourcesBuildPhase ────────────────────────────────────────────────
    w("")
    w("/* Begin PBXResourcesBuildPhase section */")
    w(f"\t\t{MAIN_RESOURCES_ID} /* Resources */ = {{")
    w(f"\t\t\tisa = PBXResourcesBuildPhase;")
    w(f"\t\t\tbuildActionMask = 2147483647;")
    w(f"\t\t\tfiles = ({ASSETS_BF} /* Assets.xcassets in Resources */);")
    w(f"\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w(f"\t\t}};")
    w("/* End PBXResourcesBuildPhase section */")

    # ── PBXSourcesBuildPhase ──────────────────────────────────────────────────
    w("")
    w("/* Begin PBXSourcesBuildPhase section */")
    w(f"\t\t{MAIN_SOURCES_ID} /* Sources */ = {{")
    w(f"\t\t\tisa = PBXSourcesBuildPhase;")
    w(f"\t\t\tbuildActionMask = 2147483647;")
    w(f"\t\t\tfiles = (")
    for p in APP_SWIFT:
        w(f"\t\t\t\t{bf(p,'app')} /* {name(p)} in Sources */,")
    w(f"\t\t\t);")
    w(f"\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w(f"\t\t}};")
    w(f"\t\t{TEST_SOURCES_ID} /* Sources (test) */ = {{")
    w(f"\t\t\tisa = PBXSourcesBuildPhase;")
    w(f"\t\t\tbuildActionMask = 2147483647;")
    w(f"\t\t\tfiles = (")
    for p in TEST_SWIFT:
        w(f"\t\t\t\t{bf(p,'test')} /* {name(p)} in Sources */,")
    w(f"\t\t\t);")
    w(f"\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    w(f"\t\t}};")
    w("/* End PBXSourcesBuildPhase section */")

    # ── XCBuildConfiguration ──────────────────────────────────────────────────
    # NOTE: Empty string values MUST be written as "" not bare semicolons.
    w("")
    w("/* Begin XCBuildConfiguration section */")

    # Project-level Debug
    w(f"\t\t{PROJ_DEBUG_ID} /* Debug */ = {{")
    w(f"\t\t\tisa = XCBuildConfiguration;")
    w(f"\t\t\tbuildSettings = {{")
    w(f"\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;")
    w(f"\t\t\t\tCLANG_ANALYZER_NONNULL = YES;")
    w(f"\t\t\t\tCLANG_ENABLE_MODULES = YES;")
    w(f"\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;")
    w(f"\t\t\t\tCLANG_WARN_BOOL_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_CONSTANT_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_EMPTY_BODY = YES;")
    w(f"\t\t\t\tCLANG_WARN_ENUM_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_INT_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_UNREACHABLE_CODE = YES;")
    w(f"\t\t\t\tCOPY_PHASE_STRIP = NO;")
    w(f"\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;")
    w(f"\t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;")
    w(f"\t\t\t\tENABLE_TESTABILITY = YES;")
    w(f"\t\t\t\tGCC_C_LANGUAGE_STANDARD = gnu17;")
    w(f"\t\t\t\tGCC_DYNAMIC_NO_PIC = NO;")
    w(f"\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;")
    w(f"\t\t\t\tGCC_OPTIMIZATION_LEVEL = 0;")
    w(f"\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (DEBUG = 1, \"$(inherited)\");")
    w(f"\t\t\t\tGCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;")
    w(f"\t\t\t\tGCC_WARN_UNUSED_FUNCTION = YES;")
    w(f"\t\t\t\tGCC_WARN_UNUSED_VARIABLE = YES;")
    w(f"\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;")
    w(f"\t\t\t\tONLY_ACTIVE_ARCH = YES;")
    w(f"\t\t\t\tSDKROOT = macosx;")
    w(f"\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;")
    w(f"\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";")
    w(f"\t\t\t}};")
    w(f"\t\t\tname = Debug;")
    w(f"\t\t}};")

    # Project-level Release
    w(f"\t\t{PROJ_RELEASE_ID} /* Release */ = {{")
    w(f"\t\t\tisa = XCBuildConfiguration;")
    w(f"\t\t\tbuildSettings = {{")
    w(f"\t\t\t\tALWAYS_SEARCH_USER_PATHS = NO;")
    w(f"\t\t\t\tCLANG_ANALYZER_NONNULL = YES;")
    w(f"\t\t\t\tCLANG_ENABLE_MODULES = YES;")
    w(f"\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;")
    w(f"\t\t\t\tCLANG_WARN_BOOL_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_CONSTANT_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_EMPTY_BODY = YES;")
    w(f"\t\t\t\tCLANG_WARN_ENUM_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_INT_CONVERSION = YES;")
    w(f"\t\t\t\tCLANG_WARN_UNREACHABLE_CODE = YES;")
    w(f"\t\t\t\tCOPY_PHASE_STRIP = YES;")
    w(f"\t\t\t\tDEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";")
    w(f"\t\t\t\tENABLE_NS_ASSERTIONS = NO;")
    w(f"\t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;")
    w(f"\t\t\t\tGCC_C_LANGUAGE_STANDARD = gnu17;")
    w(f"\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;")
    w(f"\t\t\t\tGCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;")
    w(f"\t\t\t\tGCC_WARN_UNUSED_FUNCTION = YES;")
    w(f"\t\t\t\tGCC_WARN_UNUSED_VARIABLE = YES;")
    w(f"\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;")
    w(f"\t\t\t\tSDKROOT = macosx;")
    w(f"\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = \"\";")
    w(f"\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;")
    w(f"\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-O\";")
    w(f"\t\t\t\tVALIDATE_PRODUCT = YES;")
    w(f"\t\t\t}};")
    w(f"\t\t\tname = Release;")
    w(f"\t\t}};")

    # App target Debug
    w(f"\t\t{APP_DEBUG_ID} /* Debug */ = {{")
    w(f"\t\t\tisa = XCBuildConfiguration;")
    w(f"\t\t\tbuildSettings = {{")
    w(f"\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    w(f"\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;")
    w(f"\t\t\t\tCODE_SIGN_ENTITLEMENTS = HatchBLEGUI/App/HatchBLEGUI.entitlements;")
    w(f"\t\t\t\tCODE_SIGN_STYLE = Automatic;")
    w(f"\t\t\t\tCOMBINE_HIDPI_IMAGES = YES;")
    w(f"\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;")
    w(f"\t\t\t\tDEVELOPMENT_TEAM = A5WW6PA8WT;")
    w(f"\t\t\t\tENABLE_HARDENED_RUNTIME = YES;")
    w(f"\t\t\t\tENABLE_PREVIEWS = YES;")
    w(f"\t\t\t\tINFOPLIST_FILE = HatchBLEGUI/App/Info.plist;")
    w(f"\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (\"$(inherited)\", \"@executable_path/../Frameworks\");")
    w(f"\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;")
    w(f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.hawksnest.hatchblegui;")
    w(f"\t\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";")
    w(f"\t\t\t\tSDKROOT = macosx;")
    w(f"\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;")
    w(f"\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;")
    w(f"\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";")
    w(f"\t\t\t\tSWIFT_VERSION = 5.0;")
    w(f"\t\t\t}};")
    w(f"\t\t\tname = Debug;")
    w(f"\t\t}};")

    # App target Release
    w(f"\t\t{APP_RELEASE_ID} /* Release */ = {{")
    w(f"\t\t\tisa = XCBuildConfiguration;")
    w(f"\t\t\tbuildSettings = {{")
    w(f"\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    w(f"\t\t\t\tASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;")
    w(f"\t\t\t\tCODE_SIGN_ENTITLEMENTS = HatchBLEGUI/App/HatchBLEGUI.entitlements;")
    w(f"\t\t\t\tCODE_SIGN_STYLE = Automatic;")
    w(f"\t\t\t\tCOMBINE_HIDPI_IMAGES = YES;")
    w(f"\t\t\t\tDEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";")
    w(f"\t\t\t\tDEVELOPMENT_TEAM = A5WW6PA8WT;")
    w(f"\t\t\t\tENABLE_HARDENED_RUNTIME = YES;")
    w(f"\t\t\t\tENABLE_PREVIEWS = YES;")
    w(f"\t\t\t\tINFOPLIST_FILE = HatchBLEGUI/App/Info.plist;")
    w(f"\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (\"$(inherited)\", \"@executable_path/../Frameworks\");")
    w(f"\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;")
    w(f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.hawksnest.hatchblegui;")
    w(f"\t\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";")
    w(f"\t\t\t\tSDKROOT = macosx;")
    w(f"\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = \"\";")
    w(f"\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;")
    w(f"\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;")
    w(f"\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-O\";")
    w(f"\t\t\t\tSWIFT_VERSION = 5.0;")
    w(f"\t\t\t}};")
    w(f"\t\t\tname = Release;")
    w(f"\t\t}};")

    # Test target Debug
    HOST = "$(BUILT_PRODUCTS_DIR)/HatchBLEGUI.app/Contents/MacOS/HatchBLEGUI"
    w(f"\t\t{TEST_DEBUG_ID} /* Debug */ = {{")
    w(f"\t\t\tisa = XCBuildConfiguration;")
    w(f"\t\t\tbuildSettings = {{")
    w(f"\t\t\t\tBUNDLE_LOADER = \"$(TEST_HOST)\";")
    w(f"\t\t\t\tCODE_SIGN_STYLE = Automatic;")
    w(f"\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;")
    w(f"\t\t\t\tDEVELOPMENT_TEAM = A5WW6PA8WT;")
    w(f"\t\t\t\tENABLE_TESTABILITY = YES;")
    w(f"\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;")
    w(f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.hawksnest.hatchblegui.tests;")
    w(f"\t\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";")
    w(f"\t\t\t\tSDKROOT = macosx;")
    w(f"\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;")
    w(f"\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";")
    w(f"\t\t\t\tSWIFT_VERSION = 5.0;")
    w(f"\t\t\t\tTEST_HOST = \"{HOST}\";")
    w(f"\t\t\t}};")
    w(f"\t\t\tname = Debug;")
    w(f"\t\t}};")

    # Test target Release
    w(f"\t\t{TEST_RELEASE_ID} /* Release */ = {{")
    w(f"\t\t\tisa = XCBuildConfiguration;")
    w(f"\t\t\tbuildSettings = {{")
    w(f"\t\t\t\tBUNDLE_LOADER = \"$(TEST_HOST)\";")
    w(f"\t\t\t\tCODE_SIGN_STYLE = Automatic;")
    w(f"\t\t\t\tDEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";")
    w(f"\t\t\t\tDEVELOPMENT_TEAM = A5WW6PA8WT;")
    w(f"\t\t\t\tENABLE_TESTABILITY = YES;")
    w(f"\t\t\t\tMACOSX_DEPLOYMENT_TARGET = 13.0;")
    w(f"\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = com.hawksnest.hatchblegui.tests;")
    w(f"\t\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";")
    w(f"\t\t\t\tSDKROOT = macosx;")
    w(f"\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = \"\";")
    w(f"\t\t\t\tSWIFT_COMPILATION_MODE = wholemodule;")
    w(f"\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-O\";")
    w(f"\t\t\t\tSWIFT_VERSION = 5.0;")
    w(f"\t\t\t\tTEST_HOST = \"{HOST}\";")
    w(f"\t\t\t}};")
    w(f"\t\t\tname = Release;")
    w(f"\t\t}};")

    w("/* End XCBuildConfiguration section */")

    # ── XCConfigurationList ───────────────────────────────────────────────────
    w("")
    w("/* Begin XCConfigurationList section */")

    def cfglist(lid, desc, dbg, rel):
        w(f"\t\t{lid} /* {desc} */ = {{")
        w(f"\t\t\tisa = XCConfigurationList;")
        w(f"\t\t\tbuildConfigurations = ({dbg} /* Debug */, {rel} /* Release */);")
        w(f"\t\t\tdefaultConfigurationIsVisible = 0;")
        w(f"\t\t\tdefaultConfigurationName = Debug;")
        w(f"\t\t}};")

    cfglist(PROJ_CFGLIST_ID, 'Build configuration list for PBXProject "HatchBLEGUI"',
            PROJ_DEBUG_ID, PROJ_RELEASE_ID)
    cfglist(APP_CFGLIST_ID,  'Build configuration list for PBXNativeTarget "HatchBLEGUI"',
            APP_DEBUG_ID, APP_RELEASE_ID)
    cfglist(TEST_CFGLIST_ID, 'Build configuration list for PBXNativeTarget "HatchBLEGUITests"',
            TEST_DEBUG_ID, TEST_RELEASE_ID)

    w("/* End XCConfigurationList section */")

    # ── Close ──────────────────────────────────────────────────────────────────
    w("\t};")
    w(f"\trootObject = {PROJECT_ID} /* Project object */;")
    w("}")
    return "\n".join(out)


if __name__ == "__main__":
    os.makedirs("HatchBLEGUI.xcodeproj", exist_ok=True)
    content = generate()
    path = "HatchBLEGUI.xcodeproj/project.pbxproj"
    with open(path, "w", encoding="utf-8") as f:
        f.write(content)

    # Quick validation
    import re
    defined = set(re.findall(r'^\t\t([0-9A-F]{24})', content, re.MULTILINE))
    refs    = re.findall(r'fileRef = ([0-9A-F]{24})', content)
    missing = [r for r in refs if r not in defined]

    bad_settings = []
    for m in re.finditer(r'(\w+) = ;', content):
        bad_settings.append(m.group(0))

    print(f"Written {path}  ({content.count(chr(10))} lines)")
    print(f"Objects defined: {len(defined)}")
    print(f"fileRef missing: {len(missing)}")
    print(f"Bare semicolons: {len(bad_settings)}")
    if bad_settings:
        for b in bad_settings: print(f"  BAD: {b}")
    print("OK ✓" if not missing and not bad_settings else "ERRORS FOUND ✗")
