import {execFileSync} from 'node:child_process'

import type {ExpoConfig} from 'expo/config'

import adaptiveColors from './modules/colors/adaptive-colors.json'
import {version as fullVersion} from './package.json'

/**
 * CFBundleShortVersionString takes this verbatim, and Apple accepts only
 * dot-separated numbers there, so a prerelease tag cannot go through. The
 * untouched string reaches the JS side as `extra.fullVersion`, where
 * setVersionInfo parses it for the flags isDebugBuild reads.
 */
const shippableVersion = fullVersion.split('-')[0]

const BUNDLE_ID = 'NFMTHAZVS9.com.drewvolz.stolaf'

/** The CARLS app's identifier, so a CARLS build updates the App Store's CARLS. */
const CARLS_BUNDLE_ID = 'com.rives.carls'

/** The windmill, an Icon Composer document. */
const AAO_ICON = './assets/windmill.icon'

/** The CARLS penguin, the CARLS app's own 1024px artwork. */
const CARLS_ICON = './assets/carls-penguin.xcassets/carls-penguin.appiconset/light.png'

/** All About Anything's identifier. */
const AAA_BUNDLE_ID = 'tech.frogpond.allaboutanything'

/** Windmill (Sky), an Icon Composer document, as All About Anything's primary. */
const AAA_ICON = './assets/windmill-sky.icon'

/** Android's adaptive windmill: the sky and forest behind, the windmill in front, and a silhouette for themed icons. */
const AAO_ANDROID_ICON = {
	foreground: './assets/android/windmill-foreground.png',
	background: './assets/android/windmill-background.png',
	monochrome: './assets/android/windmill-monochrome.png',
}

/** The penguin is one flat picture, so it fills the background and the foreground stays empty. */
const CARLS_ANDROID_ICON = {
	foreground: './assets/android/transparent.png',
	background: './assets/android/carls-penguin-background.png',
	monochrome: './assets/android/windmill-monochrome.png',
}

/** Windmill (Sky), Android's adaptive version. */
const AAA_ANDROID_ICON = {
	foreground: './assets/android/windmill-sky-foreground.png',
	background: './assets/android/windmill-sky-background.png',
	monochrome: './assets/android/windmill-monochrome.png',
}

/**
 * Each app's Sentry project. A variant names its own organization too, so a
 * future app can report somewhere else without code changes. A DSN only
 * routes reports, so it isn't secret.
 */
const AAO_SENTRY = {
	organization: 'frog-pond-labs',
	project: 'all-about-olaf',
	dsn: 'https://7f68e814c5c24c32a582f2ddc3d42b4c@o524787.ingest.sentry.io/5637838',
}
const CARLS_SENTRY = {
	organization: 'frog-pond-labs',
	project: 'carls',
	dsn: 'https://a539fb427f9f4380971602c1e21e6959@o524787.ingest.us.sentry.io/5637839',
}
const AAA_SENTRY = {
	organization: 'frog-pond-labs',
	project: 'all-about-anything',
	dsn: 'https://daa452d0505f2c883df86e0a0b6196fa@o524787.ingest.us.sentry.io/4512230081363968',
}

/**
 * Which app this build is, which `APP_VARIANT` must name: `aao`, `carls`,
 * `aaa`, or their `-dev` builds, which install alongside the App Store's instead of
 * replacing it on your device. There is no default, so a forgotten variant
 * fails here rather than building and launching the other app.
 *
 * `carls` and `carls-dev` build the same code as CARLS: Carleton's
 * app (`extra.app`, read by source/lib/app-identity.ts), opening on Carleton,
 * with the penguin as its icon and the windmills to switch to.
 *
 * `aaa` and `aaa-dev` build All About Anything: no default campus, so a fresh
 * install asks, with Windmill (Sky) as its icon and its own scheme, which AAO
 * and CARLS don't register.
 *
 * The identity has to differ in three places, not one: iOS keys installs on the
 * bundle identifier, the home screen shows the name, and two apps claiming the
 * same URL scheme is undefined behaviour — whichever iOS feels like wins.
 *
 * `defaultCampus` is the campus a fresh install opens on; any build can switch
 * in dev mode.
 *
 * `spokenNames` are what else Siri takes for the app's name: the campus, so a
 * question can be "Is Stav open at St. Olaf?". Apple allows three, each drawn
 * from the app's name or one its users already use. The `-dev` builds have
 * none, or Siri could not tell them from the App Store's app.
 *
 * `signalApiKey` is the app's Kickstart Signal key, or null for an app without
 * a feature request board. Signal verifies each key against the bundle
 * identifier it was registered for, so a variant takes its own: a `-dev` build
 * has none until its identifier is registered too. Like a Sentry DSN it ships
 * in the binary and isn't secret.
 *
 * Defined inline rather than imported from a helper: Expo's config loader
 * compiles this file on its own, so `import {x} from './somewhere'` throws
 * `Cannot find module` at prebuild time. See __tests__/app.config.test.ts.
 */
const VARIANTS = {
	aao: {
		app: 'aao',
		defaultCampus: 'edu.stolaf',
		displayName: 'All About Olaf',
		spokenNames: ['St. Olaf', 'Olaf'],
		bundleIdentifier: BUNDLE_ID,
		androidPackage: 'com.drewvolz.stolaf',
		scheme: 'AllAboutOlaf',
		icon: AAO_ICON,
		androidIcon: AAO_ANDROID_ICON,
		primaryIcon: 'windmill',
		sentry: AAO_SENTRY,
		signalApiKey: 'ks_live_sOB_c_zZAfsH8dG6CvSS51TYwEpcx-6vmd_SmUrltos',
	},
	'aao-dev': {
		app: 'aao',
		defaultCampus: 'edu.stolaf',
		displayName: 'AAO Dev',
		spokenNames: [],
		bundleIdentifier: `${BUNDLE_ID}.dev`,
		androidPackage: 'com.drewvolz.stolaf.dev',
		scheme: 'AllAboutOlafDev',
		icon: AAO_ICON,
		androidIcon: AAO_ANDROID_ICON,
		primaryIcon: 'windmill',
		sentry: AAO_SENTRY,
		signalApiKey: null,
	},
	carls: {
		app: 'carls',
		defaultCampus: 'edu.carleton',
		displayName: 'CARLS',
		spokenNames: ['Carleton'],
		bundleIdentifier: CARLS_BUNDLE_ID,
		androidPackage: 'com.rives.carls',
		// The CARLS app's own scheme, so links made for it still open it.
		scheme: 'carls',
		icon: CARLS_ICON,
		androidIcon: CARLS_ANDROID_ICON,
		primaryIcon: 'carls-penguin',
		sentry: CARLS_SENTRY,
		signalApiKey: null,
	},
	'carls-dev': {
		app: 'carls',
		defaultCampus: 'edu.carleton',
		displayName: 'CARLS Dev',
		spokenNames: [],
		bundleIdentifier: `${CARLS_BUNDLE_ID}.dev`,
		androidPackage: 'com.rives.carls.dev',
		scheme: 'carlsDev',
		icon: CARLS_ICON,
		androidIcon: CARLS_ANDROID_ICON,
		primaryIcon: 'carls-penguin',
		sentry: CARLS_SENTRY,
		signalApiKey: null,
	},
	aaa: {
		app: 'aaa',
		defaultCampus: null,
		displayName: 'All About Anything',
		spokenNames: [],
		bundleIdentifier: AAA_BUNDLE_ID,
		androidPackage: 'tech.frogpond.allaboutanything',
		scheme: 'allaboutanything',
		icon: AAA_ICON,
		androidIcon: AAA_ANDROID_ICON,
		primaryIcon: 'windmill-sky',
		sentry: AAA_SENTRY,
		signalApiKey: null,
	},
	'aaa-dev': {
		app: 'aaa',
		defaultCampus: null,
		displayName: 'AAA Dev',
		spokenNames: [],
		bundleIdentifier: `${AAA_BUNDLE_ID}.dev`,
		androidPackage: 'tech.frogpond.allaboutanything.dev',
		scheme: 'allaboutanythingDev',
		icon: AAA_ICON,
		androidIcon: AAA_ANDROID_ICON,
		primaryIcon: 'windmill-sky',
		sentry: AAA_SENTRY,
		signalApiKey: null,
	},
} as const

const requested = process.env.APP_VARIANT

if (!requested) {
	throw new Error(`APP_VARIANT is not set. Set it to one of ${Object.keys(VARIANTS).join(', ')}.`)
}

if (!(requested in VARIANTS)) {
	// Loudly, rather than quietly building another app's identity under a typo.
	throw new Error(`APP_VARIANT="${requested}" is not one of ${Object.keys(VARIANTS).join(', ')}.`)
}

const variant = VARIANTS[requested as keyof typeof VARIANTS]

/**
 * The short git SHA of the checkout, which says which commit a build came
 * from. Undefined outside a git checkout.
 */
function commitSha(): string | undefined {
	try {
		return execFileSync('git', ['rev-parse', '--short', 'HEAD'], {
			encoding: 'utf8',
			stdio: ['ignore', 'pipe', 'ignore'],
		}).trim()
	} catch {
		return undefined
	}
}

const commit = commitSha()

/**
 * The build number: Xcode Cloud's, when it sets one. A local build has no such
 * counter, so it takes the commit's SHA, which says which commit a device is
 * running. A SHA is not a number, so this suits a build to your own device,
 * never an upload to App Store Connect (CI always sets one). Falls back to a
 * fixed number outside a git checkout.
 */
const buildNumber = process.env.CI_BUILD_NUMBER ?? commit ?? '17'

/**
 * The declarative description of the iOS project.
 */
const config: ExpoConfig = {
	// Constant across variants: this also names the generated Xcode project,
	// its target, its scheme and its directory. The variant's own name goes to
	// CFBundleDisplayName below, which is what the home screen shows.
	name: 'All About Anything',
	slug: 'all-about-anything',
	scheme: variant.scheme,
	version: shippableVersion,

	// The contract between a build's native code and the JS bundle it will
	// load: a build only accepts bundles with a matching runtimeVersion.
	//
	// `fingerprint` hashes the native inputs, so it changes exactly when the
	// native project does -- which is the right granularity here, where ios/ is
	// generated from this file and plugins/. `appVersion` would hold at 2.8.0
	// across native changes, and `nativeVersion` would change on every CI build
	// number even when nothing native moved.
	//
	// Inert until expo-updates or expo-dev-client is installed: the policy is
	// resolved by their tooling, and it is their config plugin that writes the
	// value into the Info.plist.
	runtimeVersion: {policy: 'fingerprint'},
	platforms: ['ios', 'android'],
	userInterfaceStyle: 'automatic',

	experiments: {
		typedRoutes: true,
	},

	// No `orientation` here. Its three presets are portrait
	// (portrait + upside-down), landscape (both landscapes) and default (all
	// four); we allow all four *except* upside-down, which none of them
	// expresses. `withOrientation` steps aside when
	// `ios.infoPlist.UISupportedInterfaceOrientations` is set, and warns if
	// `orientation` is also set — so setting both would only add noise.

	ios: {
		bundleIdentifier: variant.bundleIdentifier,
		// Written into every target as DEVELOPMENT_TEAM. Without it, `expo run:ios
		// --device` reads the Mac's signing certificates to pick a team itself,
		// and fails, as pnpm-workspace.yaml removes the node-forge it reads them
		// with.
		//
		// APPLE_TEAM_ID names another team for a local build, for someone who
		// cannot sign as this one. An empty one counts as unset.
		appleTeamId: process.env.APPLE_TEAM_ID || 'TMK6S7TPX2',
		// plugins/with-alternate-icons adds the others.
		icon: variant.icon,
		// Xcode Cloud's build number becomes an input to generation rather than
		// something agvtool edits afterwards.
		buildNumber,
		supportsTablet: true,

		// Expo's schema covers both keys the PrivacyInfo.xcprivacy needs, so no
		// plugin.
		privacyManifests: {
			// Location: the map shows where you are on campus and nothing else.
			// The coordinate never leaves the device, is not tied to an account,
			// and is not used for tracking.
			//
			// The rest is what Sentry sends when sharing is on (the Settings
			// switch): crash reports, performance traces, counts of which screens
			// and features are used, and a random ID made per install. None of it
			// is tied to a person, and none of it is used for tracking.
			NSPrivacyCollectedDataTypes: [
				{
					NSPrivacyCollectedDataType: 'NSPrivacyCollectedDataTypePreciseLocation',
					NSPrivacyCollectedDataTypeLinked: false,
					NSPrivacyCollectedDataTypeTracking: false,
					NSPrivacyCollectedDataTypePurposes: ['NSPrivacyCollectedDataTypePurposeAppFunctionality'],
				},
				{
					NSPrivacyCollectedDataType: 'NSPrivacyCollectedDataTypeCrashData',
					NSPrivacyCollectedDataTypeLinked: false,
					NSPrivacyCollectedDataTypeTracking: false,
					NSPrivacyCollectedDataTypePurposes: ['NSPrivacyCollectedDataTypePurposeAppFunctionality'],
				},
				{
					NSPrivacyCollectedDataType: 'NSPrivacyCollectedDataTypePerformanceData',
					NSPrivacyCollectedDataTypeLinked: false,
					NSPrivacyCollectedDataTypeTracking: false,
					NSPrivacyCollectedDataTypePurposes: ['NSPrivacyCollectedDataTypePurposeAppFunctionality'],
				},
				{
					NSPrivacyCollectedDataType: 'NSPrivacyCollectedDataTypeProductInteraction',
					NSPrivacyCollectedDataTypeLinked: false,
					NSPrivacyCollectedDataTypeTracking: false,
					NSPrivacyCollectedDataTypePurposes: ['NSPrivacyCollectedDataTypePurposeAnalytics'],
				},
				{
					NSPrivacyCollectedDataType: 'NSPrivacyCollectedDataTypeDeviceID',
					NSPrivacyCollectedDataTypeLinked: false,
					NSPrivacyCollectedDataTypeTracking: false,
					NSPrivacyCollectedDataTypePurposes: ['NSPrivacyCollectedDataTypePurposeAnalytics'],
				},
			],
			NSPrivacyAccessedAPITypes: [
				{
					NSPrivacyAccessedAPIType: 'NSPrivacyAccessedAPICategoryFileTimestamp',
					NSPrivacyAccessedAPITypeReasons: ['C617.1', '0A2A.1', '3B52.1'],
				},
				{
					NSPrivacyAccessedAPIType: 'NSPrivacyAccessedAPICategoryUserDefaults',
					NSPrivacyAccessedAPITypeReasons: ['CA92.1'],
				},
				{
					NSPrivacyAccessedAPIType: 'NSPrivacyAccessedAPICategorySystemBootTime',
					NSPrivacyAccessedAPITypeReasons: ['35F9.1'],
				},
				{
					NSPrivacyAccessedAPIType: 'NSPrivacyAccessedAPICategoryDiskSpace',
					NSPrivacyAccessedAPITypeReasons: ['E174.1', '85F4.1'],
				},
			],
		},

		infoPlist: {
			CFBundleDisplayName: variant.displayName,
			...(variant.spokenNames.length > 0 && {
				INAlternativeAppNames: variant.spokenNames.map((name) => ({INAlternativeAppName: name})),
			}),

			// iOS 27 traps at launch in
			// `__UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`
			// for any app that has not adopted the UIScene lifecycle -- what was
			// a runtime warning through iOS 26 is now EXC_BREAKPOINT before
			// React Native starts, so the app dies with no JS error and no
			// usable console output.
			//
			// Declaring the manifest is the adoption UIKit checks for. There is
			// deliberately no `UISceneConfigurations`: without one UIKit creates
			// a default scene and the window AppDelegate already builds keeps
			// working, so this stays a plist change rather than a rewrite of how
			// the root view is hosted.
			UIApplicationSceneManifest: {
				UIApplicationSupportsMultipleScenes: false,
				UISceneConfigurations: {
					UIWindowSceneSessionRoleApplication: [
						{
							UISceneConfigurationName: 'Default Configuration',
							UISceneDelegateClassName: '$(PRODUCT_MODULE_NAME).SceneDelegate',
						},
					],
				},
			},

			// Without these, iOS answers canOpenURL "no" for calls and email on
			// every device, so the app could not tell whether it can call or email.
			LSApplicationQueriesSchemes: ['tel', 'mailto'],

			CADisableMinimumFrameDurationOnPhone: true,
			ITSAppUsesNonExemptEncryption: false,

			// The server is plain HTTP in places, and mDNS discovery talks to
			// whatever ccc-server instance is on the local network.
			NSAppTransportSecurity: {
				NSAllowsArbitraryLoadsInWebContent: true,
				NSExceptionDomains: {
					localhost: {NSTemporaryExceptionAllowsInsecureHTTPLoads: true},
					// KRLX's stream server offers no forward-secret cipher. A device
					// loads the stream in mediaplaybackd, outside the app's ATS, but
					// the simulator loads it in the app, where ATS refuses it.
					's3.voscast.com': {NSExceptionRequiresForwardSecrecy: false},
				},
			},
			NSBonjourServices: ['_ccc-server._tcp.'],
			NSLocalNetworkUsageDescription:
				'Used in development mode to discover a local ccc-server instance on the same network.',
			NSLocationWhenInUseUsageDescription: 'Shows your location on the campus map.',
			NSSpeechRecognitionUsageDescription:
				'Turns what is said on the radio into captions you can read along with. The audio is processed on your device.',

			// Radio playback continues when the screen locks, and ignores the
			// silent switch — see the AppDelegate plugin for the other half.
			UIBackgroundModes: ['audio'],

			UIStatusBarHidden: false,
			UIStatusBarStyle: 'UIStatusBarStyleDarkContent',
			UIViewControllerBasedStatusBarAppearance: false,

			// The phone allows everything but upside-down. No `orientation`
			// preset expresses that, so the array is spelled out.
			UISupportedInterfaceOrientations: [
				'UIInterfaceOrientationPortrait',
				'UIInterfaceOrientationLandscapeLeft',
				'UIInterfaceOrientationLandscapeRight',
			],

			// No `UISupportedInterfaceOrientations~ipad`: with `supportsTablet`
			// and no `requireFullScreen`, `withRequiresFullScreen` overwrites it
			// with all four orientations, which iPad multitasking demands and
			// which is what the project already declares. Setting it here would
			// look authoritative while being ignored.

			UIRequiredDeviceCapabilities: ['armv7'],
		},
	},

	android: {
		package: variant.androidPackage,
		// Play requires a whole number that rises with each upload; CI sets it.
		versionCode: Number(process.env.ANDROID_VERSION_CODE ?? '1'),
		adaptiveIcon: {
			foregroundImage: variant.androidIcon.foreground,
			monochromeImage: variant.androidIcon.monochrome,
			backgroundImage: variant.androidIcon.background,
		},
		predictiveBackGestureEnabled: true,
		// Android matches a link's scheme case by case, and a browser lowercases
		// the scheme of a link it hands over, so `AllAboutOlaf://` from a web page
		// arrives as `allaboutolaf://`. Prebuild registers `scheme` as written;
		// this adds its lowercase spelling beside it. Expo Router reads the path
		// whatever the scheme, so both open the same screen.
		intentFilters:
			variant.scheme === variant.scheme.toLowerCase()
				? []
				: [
						{
							action: 'VIEW',
							category: ['BROWSABLE', 'DEFAULT'],
							data: [{scheme: variant.scheme.toLowerCase()}],
						},
					],
		// The map's location, and the radio's playback with the screen off. No
		// POST_NOTIFICATIONS: the radio's lock-screen controls are a media
		// session's notification, which Android shows without it, and nothing
		// asks for it, so on Android 13 and later it would never be granted.
		permissions: [
			'android.permission.ACCESS_COARSE_LOCATION',
			'android.permission.ACCESS_FINE_LOCATION',
			'android.permission.FOREGROUND_SERVICE',
			'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK',
			// Radio show reminders arrive a minute before the show. Without this,
			// Android 12+ sets them as inexact alarms, which it may hold back by
			// minutes, until after the show has begun. Android 14+ leaves it off on
			// a new install; the reminders' explainer offers its Settings page once.
			'android.permission.SCHEDULE_EXACT_ALARM',
		],
		blockedPermissions: [
			'android.permission.RECORD_AUDIO',
			'android.permission.READ_CALENDAR',
			'android.permission.WRITE_CALENDAR',
			// expo-image-picker declares these up to Android 12, but the library
			// picker the problem report uses hands back a URI the app may read
			// without them, and Play asks why an app holds broad storage access.
			'android.permission.READ_EXTERNAL_STORAGE',
			'android.permission.WRITE_EXTERNAL_STORAGE',
			// Expo's template asks for it so a debug build can draw React Native's
			// overlays; the app draws over nothing else, and Play treats it as a
			// sensitive permission.
			'android.permission.SYSTEM_ALERT_WINDOW',
		],
	},

	extra: {
		fullVersion,
		commit,
		app: variant.app,
		defaultCampus: variant.defaultCampus,
		primaryIcon: variant.primaryIcon,
		sentry: {dsn: variant.sentry.dsn},
		featureRequests: variant.signalApiKey !== null,
	},

	plugins: [
		[
			'expo-build-properties',
			{
				ios: {
					deploymentTarget: '27.0',

					// Point CC/CXX at React Native's ccache wrappers, which only CI
					// asks for. A local build gets the plain compiler unless the
					// environment opts in.
					ccacheEnabled: process.env.USE_CCACHE === '1',
				},
				android: {
					// R8, which Expo's template turns on already; said here so it
					// cannot be switched off unnoticed. Every pull request's
					// emulator screenshots run a minified release build, so a
					// missing keep rule shows up there before it reaches Play.
					// The libraries carry their own consumer rules (Expo modules,
					// React Native, Reanimated and Worklets, Sentry, MapLibre's SDK),
					// and so does expo-modules-core for the Kotlin modules in
					// modules/, which keeps their Module and Record classes.
					enableMinifyInReleaseBuilds: true,
					// Not shrinkResources: React Native looks the bundle's images
					// up as drawables by a name built at runtime, which the
					// resource shrinker cannot see, so it can strip a picture
					// that nothing misses until a screen draws it blank.
					enableShrinkResourcesInReleaseBuilds: false,
					// The MapLibre React Native wrapper ships no consumer rules of
					// its own, and its GeoJSON types go through Gson by reflection.
					extraProguardRules: [
						'-keep class org.maplibre.reactnative.** { *; }',
						'-keep class org.maplibre.geojson.** { *; }',
					].join('\n'),
				},
			},
		],
		'expo-router',
		// The Report a Problem screen picks through PHPickerViewController, which
		// asks for no permission; these strings exist because the module links
		// the photo-library and camera APIs, and App Store Connect rejects a
		// binary that links them without a purpose string.
		[
			'expo-image-picker',
			{
				photosPermission: 'Photos you choose are attached to a problem report you send.',
				cameraPermission: 'Photos you take are attached to a problem report you send.',
				microphonePermission: false,
			},
		],
		// The radio plays through this module, never records. Background playback
		// is already declared above, so the plugin adds only what it cannot skip;
		// `false` drops the microphone usage string it would otherwise write.
		['expo-audio', {microphonePermission: false}],
		// Radio show reminders are local notifications, which need no push. The
		// plugin applies itself even when unlisted and adds the aps-environment
		// entitlement, which every variant's App ID would then have to carry.
		// Android draws a notification's small icon as a silhouette in the
		// status bar, so the full-colour app icon would be a white blob: the
		// windmill, cut from the themed icon's monochrome layer, and the
		// college's gold to tint it in the shade.
		[
			'expo-notifications',
			{
				enableRemoteNotifications: false,
				icon: './assets/android/notification-icon.png',
				color: '#8B7512',
			},
		],
		// Adding an event goes through the system editor, which needs no
		// calendar access, but the module links EventKit, and App Store Connect
		// rejects an upload that does so without a calendar usage string
		// (ITMS-90683). The plugin applies itself even when unlisted and adds
		// its usage strings; `false` removes one, so reminders stay out.
		[
			'expo-calendar',
			{
				calendarPermission:
					'We use your calendar to add events to your calendar so that you remember what you wanted to attend.',
				remindersPermission: false,
			},
		],
		// Adds the MapLibre SDK to the generated project. On iOS that is a
		// Swift Package pulling a prebuilt MapLibre.xcframework from
		// maplibre-gl-native-distribution -- no pod source build, and no
		// access token anywhere in the pipeline.
		'@maplibre/maplibre-react-native',
		// Wraps the bundle phase so a Release build uploads its source maps, and
		// adds a phase that uploads the dSYMs. Both skip Debug builds, which is
		// all GitHub Actions and `mise run device` make. The auth token comes from
		// the build environment; passing it here would write it into
		// ios/sentry.properties.
		//
		// with-sentry-debug-files-environment edits a phase this plugin writes,
		// and Expo runs a later plugin's project mod first, so it goes above.
		'./plugins/with-sentry-debug-files-environment',
		'./plugins/with-sentry-cli-executable',
		'./plugins/with-tree-shaking',
		// Xcode's own build phases read app.config.ts too, so ios/ remembers its variant.
		['./plugins/with-app-variant', {variant: requested}],
		[
			'@sentry/react-native/expo',
			{
				organization: variant.sentry.organization,
				project: variant.sentry.project,
				// Sentry's Android Gradle plugin, which uploads R8's mapping and
				// the native symbols so an obfuscated Android stack trace reads
				// as source. It uploads only where the source maps do: not when
				// SENTRY_DISABLE_AUTO_UPLOAD is set, as the pull-request build and
				// a release without SENTRY_AUTH_TOKEN set it.
				experimental_android: {
					enableAndroidGradlePlugin: true,
					autoUploadProguardMapping: true,
					uploadNativeSymbols: true,
					autoUploadNativeSymbols: true,
					// Not the native libraries' C++ sources with every release:
					// the symbols alone name the function and the line.
					includeNativeSources: false,
				},
			},
		],
		// react-native-enriched-markdown 1.0.2 dropped its Expo config plugin;
		// its options now live in the `enriched-markdown` block of package.json.
		'./plugins/with-app-delegate-customizations',
		// DebugSwift, in Debug builds only; Release never links it.
		'./plugins/with-debug-swift',
		// The App Intents and Spotlight entities Siri answers from.
		'./plugins/with-app-intents',
		// Anonymous feature requests, through KickstartSignal's board, in the apps with a key.
		['./plugins/with-kickstart-sdk', {apiKey: variant.signalApiKey}],
		// Every variant bundles every icon but its primary; the campus decides which Customize offers.
		['./plugins/with-alternate-icons', {primary: variant.primaryIcon}],
		'./plugins/with-custom-symbols',
		'./plugins/with-xcuitest-target',
		'./plugins/with-binary-stripping',
		'./plugins/with-inhibit-pod-warnings',
		// Android's Material 3 theme, with Material You's dynamic colour, and
		// the fixed day/night colours @frogpond/colors reads as resources there.
		// JSON, as this file cannot import the TypeScript that exports them.
		['./plugins/with-material-theme', {colors: adaptiveColors}],
		// The launcher's name, which Expo would otherwise take from `name` above.
		['./plugins/with-android-app-name', {name: variant.displayName}],
		// Play's upload key for a release build when CI provides one, and the
		// debug key otherwise; see .github/workflows/android-release.yml.
		'./plugins/with-android-release-signing',
	],
}

export default config
