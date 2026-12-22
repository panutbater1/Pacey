#!/usr/bin/env node
// Makes ios/Pacey.xcodeproj (and the app icon / launch colour in ios/Pacey/Assets.xcassets).
//   node ios/make_project.js
// The project is committed, so you only need this after changing the targets below.
// Each target's code lives in a plain folder (Xcode 16+ "synchronized folder"): any file
// dropped into ios/Pacey/ is in the app, no project edits needed.
// Phase 2 (lock screen): add a widget extension target to TARGETS with its own folder.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const iosDir = __dirname;
const repo = path.join(iosDir, '..');
const projDir = path.join(iosDir, 'Pacey.xcodeproj');

// Stable 24-hex ids, so re-running gives the same file.
const id = (name) => crypto.createHash('md5').update('pacey:' + name).digest('hex').slice(0, 24).toUpperCase();

// ---------- pbxproj writer
function q(s) {
  s = String(s);
  if (/^[A-Za-z0-9_$./]+$/.test(s) && !/^\$\(/.test(s) && s !== '') return s;
  return '"' + s.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '\\n').replace(/\t/g, '\\t') + '"';
}
function val(v, ind) {
  const pad = '\t'.repeat(ind);
  if (Array.isArray(v)) {
    if (!v.length) return '(\n' + pad + ')';
    return '(\n' + v.map((x) => pad + '\t' + val(x, ind + 1) + ',\n').join('') + pad + ')';
  }
  if (v && typeof v === 'object') {
    const keys = Object.keys(v);
    return '{\n' + keys.map((k) => pad + '\t' + q(k) + ' = ' + val(v[k], ind + 1) + ';\n').join('') + pad + '}';
  }
  return q(v);
}

// ---------- assets (icon comes from the LogoTilt icon used by the laptop and web apps)
function writeAssets() {
  const a = path.join(iosDir, 'Pacey', 'Assets.xcassets');
  const json = (p, o) => { fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, JSON.stringify(o, null, 2) + '\n'); };
  json(path.join(a, 'Contents.json'), { info: { author: 'xcode', version: 1 } });
  json(path.join(a, 'AppIcon.appiconset', 'Contents.json'), {
    images: [{ filename: 'AppIcon.png', idiom: 'universal', platform: 'ios', size: '1024x1024' }],
    info: { author: 'xcode', version: 1 },
  });
  fs.copyFileSync(path.join(repo, 'desktop', 'app', 'icon.png'), path.join(a, 'AppIcon.appiconset', 'AppIcon.png'));
  json(path.join(a, 'LaunchBackground.colorset', 'Contents.json'), {
    colors: [{ color: { 'color-space': 'srgb', components: { red: '0x1A', green: '0x1A', blue: '0x1C', alpha: '1.000' } }, idiom: 'universal' }],
    info: { author: 'xcode', version: 1 },
  });
}

// ---------- the build step that puts the web app inside the iPhone app
const webScript = [
  '# Builds the web version (same as `npm run web`) and copies web-dist/ into the app as "web".',
  'export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.volta/bin:$PATH"',
  'if [ -s "$HOME/.nvm/nvm.sh" ] && ! command -v node >/dev/null 2>&1; then . "$HOME/.nvm/nvm.sh"; fi',
  'if ! command -v node >/dev/null 2>&1; then',
  '  echo "error: Node.js was not found. Install it from https://nodejs.org and build again."',
  '  exit 1',
  'fi',
  'REPO="$SRCROOT/.."',
  'node "$REPO/web/build.js" || { echo "error: Building the web app failed (see above)."; exit 1; }',
  'DEST="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/web"',
  'mkdir -p "$DEST"',
  'rsync -a --delete "$REPO/web-dist/" "$DEST/"',
  'test -f "$DEST/index.html" || { echo "error: index.html missing from the web app."; exit 1; }',
].join('\n') + '\n';

// ---------- targets
const TARGETS = [
  {
    name: 'Pacey',
    folder: 'Pacey',
    productType: 'com.apple.product-type.application',
    product: 'Pacey.app',
    fileType: 'wrapper.application',
    scripts: [{ name: 'Build web app', script: webScript }],
    settings: {
      ASSETCATALOG_COMPILER_APPICON_NAME: 'AppIcon',
      CODE_SIGN_STYLE: 'Automatic',
      CURRENT_PROJECT_VERSION: '1',
      DEVELOPMENT_TEAM: '',
      ENABLE_PREVIEWS: 'YES',
      ENABLE_USER_SCRIPT_SANDBOXING: 'NO',
      GENERATE_INFOPLIST_FILE: 'YES',
      INFOPLIST_FILE: 'Pacey-Info.plist',
      INFOPLIST_KEY_CFBundleDisplayName: 'Pacey',
      INFOPLIST_KEY_LSApplicationCategoryType: 'public.app-category.health-fitness',
      INFOPLIST_KEY_NSLocationWhenInUseUsageDescription: 'Pacey only uses your location when you choose to send it to a friend.',
      INFOPLIST_KEY_NSSupportsLiveActivities: 'YES',
      INFOPLIST_KEY_UIApplicationSceneManifest_Generation: 'YES',
      INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents: 'YES',
      INFOPLIST_KEY_UISupportedInterfaceOrientations: 'UIInterfaceOrientationPortrait',
      INFOPLIST_KEY_UIUserInterfaceStyle: 'Dark',
      IPHONEOS_DEPLOYMENT_TARGET: '17.0',
      LD_RUNPATH_SEARCH_PATHS: ['$(inherited)', '@executable_path/Frameworks'],
      MARKETING_VERSION: '1.0',
      PRODUCT_BUNDLE_IDENTIFIER: '$(PACEY_BUNDLE_ID)',
      PRODUCT_NAME: '$(TARGET_NAME)',
      SUPPORTED_PLATFORMS: 'iphoneos iphonesimulator',
      SUPPORTS_MACCATALYST: 'NO',
      SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD: 'NO',
      SWIFT_EMIT_LOC_STRINGS: 'YES',
      SWIFT_VERSION: '5.0',
      TARGETED_DEVICE_FAMILY: '1',
    },
  },
];

const projectSettings = {
  common: {
    ALWAYS_SEARCH_USER_PATHS: 'NO',
    ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS: 'YES',
    CLANG_ENABLE_MODULES: 'YES',
    CLANG_ENABLE_OBJC_ARC: 'YES',
    COPY_PHASE_STRIP: 'NO',
    ENABLE_STRICT_OBJC_MSGSEND: 'YES',
    ENABLE_USER_SCRIPT_SANDBOXING: 'NO',
    GCC_NO_COMMON_BLOCKS: 'YES',
    IPHONEOS_DEPLOYMENT_TARGET: '17.0',
    LOCALIZATION_PREFERS_STRING_CATALOGS: 'YES',
    SDKROOT: 'iphoneos',
  },
  Debug: {
    DEBUG_INFORMATION_FORMAT: 'dwarf',
    ENABLE_TESTABILITY: 'YES',
    GCC_OPTIMIZATION_LEVEL: '0',
    GCC_PREPROCESSOR_DEFINITIONS: ['DEBUG=1', '$(inherited)'],
    ONLY_ACTIVE_ARCH: 'YES',
    SWIFT_ACTIVE_COMPILATION_CONDITIONS: 'DEBUG $(inherited)',
    SWIFT_OPTIMIZATION_LEVEL: '-Onone',
  },
  Release: {
    DEBUG_INFORMATION_FORMAT: 'dwarf-with-dsym',
    SWIFT_COMPILATION_MODE: 'wholemodule',
    VALIDATE_PRODUCT: 'YES',
  },
};

// ---------- build the object graph
function makeProject() {
  const o = {};
  const ids = {
    project: id('project'),
    mainGroup: id('mainGroup'),
    products: id('products'),
    xcconfig: id('xcconfig'),
    infoPlist: id('infoPlist'),
    readme: id('readme'),
    projectConfigs: id('projectConfigs'),
  };
  const configNames = ['Debug', 'Release'];

  o[ids.xcconfig] = { isa: 'PBXFileReference', lastKnownFileType: 'text.xcconfig', path: 'Pacey.xcconfig', sourceTree: '<group>' };
  o[ids.infoPlist] = { isa: 'PBXFileReference', lastKnownFileType: 'text.plist.xml', path: 'Pacey-Info.plist', sourceTree: '<group>' };
  o[ids.readme] = { isa: 'PBXFileReference', lastKnownFileType: 'net.daringfireball.markdown', path: 'README.md', sourceTree: '<group>' };

  const targetIds = [];
  const productRefs = [];
  const folderGroups = [];
  for (const t of TARGETS) {
    const tid = id('target:' + t.name);
    const group = id('group:' + t.folder);
    const product = id('product:' + t.name);
    const configs = id('configs:' + t.name);
    targetIds.push(tid);
    productRefs.push(product);
    folderGroups.push(group);

    o[group] = { isa: 'PBXFileSystemSynchronizedRootGroup', path: t.folder, sourceTree: '<group>' };
    o[product] = { isa: 'PBXFileReference', explicitFileType: t.fileType, includeInIndex: '0', path: t.product, sourceTree: 'BUILT_PRODUCTS_DIR' };

    const phases = [];
    const sources = id('sources:' + t.name), frameworks = id('frameworks:' + t.name), resources = id('resources:' + t.name);
    o[sources] = { isa: 'PBXSourcesBuildPhase', buildActionMask: '2147483647', files: [], runOnlyForDeploymentPostprocessing: '0' };
    o[frameworks] = { isa: 'PBXFrameworksBuildPhase', buildActionMask: '2147483647', files: [], runOnlyForDeploymentPostprocessing: '0' };
    o[resources] = { isa: 'PBXResourcesBuildPhase', buildActionMask: '2147483647', files: [], runOnlyForDeploymentPostprocessing: '0' };
    phases.push(sources, frameworks, resources);
    for (const s of t.scripts || []) {
      const sid = id('script:' + t.name + ':' + s.name);
      o[sid] = {
        isa: 'PBXShellScriptBuildPhase', alwaysOutOfDate: '1', buildActionMask: '2147483647', files: [],
        inputFileListPaths: [], inputPaths: [], name: s.name, outputFileListPaths: [], outputPaths: [],
        runOnlyForDeploymentPostprocessing: '0', shellPath: '/bin/sh', shellScript: s.script,
      };
      phases.push(sid);
    }

    const cfgIds = configNames.map((c) => {
      const cid = id('config:' + t.name + ':' + c);
      o[cid] = { isa: 'XCBuildConfiguration', baseConfigurationReference: ids.xcconfig, buildSettings: t.settings, name: c };
      return cid;
    });
    o[configs] = { isa: 'XCConfigurationList', buildConfigurations: cfgIds, defaultConfigurationIsVisible: '0', defaultConfigurationName: 'Release' };

    o[tid] = {
      isa: 'PBXNativeTarget', buildConfigurationList: configs, buildPhases: phases, buildRules: [], dependencies: [],
      fileSystemSynchronizedGroups: [group], name: t.name, packageProductDependencies: [], productName: t.name,
      productReference: product, productType: t.productType,
    };
  }

  o[ids.products] = { isa: 'PBXGroup', children: productRefs, name: 'Products', sourceTree: '<group>' };
  o[ids.mainGroup] = { isa: 'PBXGroup', children: [ids.readme, ids.xcconfig, ids.infoPlist, ...folderGroups, ids.products], sourceTree: '<group>' };

  const projCfgIds = configNames.map((c) => {
    const cid = id('projectConfig:' + c);
    o[cid] = { isa: 'XCBuildConfiguration', buildSettings: Object.assign({}, projectSettings.common, projectSettings[c]), name: c };
    return cid;
  });
  o[ids.projectConfigs] = { isa: 'XCConfigurationList', buildConfigurations: projCfgIds, defaultConfigurationIsVisible: '0', defaultConfigurationName: 'Release' };

  const targetAttributes = {};
  for (const tid of targetIds) targetAttributes[tid] = { CreatedOnToolsVersion: '26.0' };
  o[ids.project] = {
    isa: 'PBXProject',
    attributes: { BuildIndependentTargetsInParallel: '1', LastSwiftUpdateCheck: '2600', LastUpgradeCheck: '2600', TargetAttributes: targetAttributes },
    buildConfigurationList: ids.projectConfigs, developmentRegion: 'en', hasScannedForEncodings: '0',
    knownRegions: ['en', 'Base'], mainGroup: ids.mainGroup, minimizedProjectReferenceProxies: '1',
    preferredProjectObjectVersion: '77', productRefGroup: ids.products, projectDirPath: '', projectRoot: '', targets: targetIds,
  };

  // Group objects by isa, like Xcode does.
  const byIsa = {};
  for (const [k, v] of Object.entries(o)) (byIsa[v.isa] = byIsa[v.isa] || []).push([k, v]);
  let body = '';
  for (const isa of Object.keys(byIsa).sort()) {
    body += '\n/* Begin ' + isa + ' section */\n';
    for (const [k, v] of byIsa[isa].sort((a, b) => a[0].localeCompare(b[0]))) body += '\t\t' + k + ' = ' + val(v, 2) + ';\n';
    body += '/* End ' + isa + ' section */\n';
  }
  const text = '// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 77;\n\tobjects = {\n' +
    body + '\t};\n\trootObject = ' + ids.project + ';\n}\n';
  return { text, ids, targetIds };
}

function scheme(targetId, ids) {
  const ref = `
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${targetId}"
               BuildableName = "Pacey.app"
               BlueprintName = "Pacey"
               ReferencedContainer = "container:Pacey.xcodeproj">
            </BuildableReference>`;
  return `<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">${ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">${ref.replace(/\n {3}/g, '\n')}
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
`;
}

writeAssets();
const { text, ids, targetIds } = makeProject();
fs.mkdirSync(path.join(projDir, 'xcshareddata', 'xcschemes'), { recursive: true });
fs.writeFileSync(path.join(projDir, 'project.pbxproj'), text);
fs.writeFileSync(path.join(projDir, 'xcshareddata', 'xcschemes', 'Pacey.xcscheme'), scheme(targetIds[0], ids));
console.log('Made ios/Pacey.xcodeproj');
