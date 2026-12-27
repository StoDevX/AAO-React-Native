import {existsSync, readdirSync} from 'node:fs'
import {join, relative} from 'node:path'

import {withAppDelegate, withXcodeProject} from '@expo/config-plugins'
import type {ConfigPlugin} from '@expo/config-plugins'
import type {XcodeProject} from 'xcode'

const APP_TARGET = 'AllAboutAnything'

/** The group the files show under in Xcode. */
const GROUP = 'AppIntents'

/** Where the App Intents live, relative to the repository root. */
const SOURCE_DIR = 'modules/campus-answers/ios/AppTarget'

/**
 * Names the SDK in a compilation condition, `CAMPUS_SDK_270300` for iOS 27.3,
 * since Swift cannot ask which SDK it builds against. `@AppIntent(.tool)`
 * needs 27.3; see CampusIntents.swift.
 */
const SDK_CONDITION = 'CAMPUS_SDK_$(SDK_VERSION_MINOR)'

/**
 * Read one record out of a pbxproj section. Sections interleave records with
 * `<uuid>_comment` strings, so every lookup is `T | string` until narrowed.
 *
 * Duplicated rather than shared: Expo compiles each plugin file on its own, so
 * a relative import of a sibling .ts does not resolve at prebuild time.
 */
function entryIn<T>(section: Record<string, T | string>, key: string, what: string): T {
	let entry = section[key]
	if (typeof entry === 'string' || entry === undefined) {
		throw new Error(`${what} is missing from the Xcode project.`)
	}
	return entry
}

/** A target's `SWIFT_ACTIVE_COMPILATION_CONDITIONS` with the SDK's added. */
export function withSdkCondition(existing: string | undefined): string {
	let conditions = existing?.replaceAll('"', '') ?? '$(inherited)'
	return conditions.includes(SDK_CONDITION) ? `"${conditions}"` : `"${conditions} ${SDK_CONDITION}"`
}

/** Adds a group for the directory at `path` to the project's top level, and returns its key. */
function addGroup(project: XcodeProject, name: string, path: string): string {
	let {uuid} = project.addPbxGroup([], name, path)
	project.addToPbxGroup(uuid, project.getFirstProject().firstProject.mainGroup)
	return uuid
}

type SourceOptions = {
	/** The Swift files' names. */
	files: string[]
	/** How the generated project refers to their directory, relative to `ios/`. */
	projectPath: string
}

/**
 * Compile the App Intents into the app target itself. Xcode writes the list of
 * intents Siri reads from the sources of the target it builds, and a CocoaPods
 * static library's are left out of the app's, so they cannot live in the
 * module's pod beside the Swift they call.
 */
export function addAppIntents(
	project: XcodeProject,
	targetName: string,
	{files, projectPath}: SourceOptions,
): XcodeProject {
	let targetKey = project.findTargetKey(targetName)
	if (!targetKey) {
		throw new Error(`There is no \`${targetName}\` target in the Xcode project.`)
	}

	let groupKey = project.findPBXGroupKey({name: GROUP}) ?? addGroup(project, GROUP, projectPath)
	let references = project.pbxFileReferenceSection()
	for (let name of files) {
		// Named relative to the group. False for a file an earlier prebuild added.
		let file = project.addSourceFile(name, {target: targetKey}, groupKey)
		if (!file) continue
		// xcode writes a field it has no value for as the bare word `undefined`.
		let reference = entryIn(references, file.fileRef ?? '', `the reference to ${name}`)
		for (let [field, value] of Object.entries(reference)) {
			if (value === undefined) Reflect.deleteProperty(reference, field)
		}
	}

	let target = entryIn(project.pbxNativeTargetSection(), targetKey, `the ${targetName} target`)
	let list = entryIn(
		project.pbxXCConfigurationList(),
		target.buildConfigurationList,
		`the build configuration list for ${targetName}`,
	)
	let configurations = project.pbxXCBuildConfigurationSection()
	for (let entry of list.buildConfigurations) {
		let {buildSettings} = entryIn(
			configurations,
			entry.value,
			`build configuration ${entry.comment}`,
		)
		buildSettings.SWIFT_ACTIVE_COMPILATION_CONDITIONS = withSdkCondition(
			buildSettings.SWIFT_ACTIVE_COMPILATION_CONDITIONS as string | undefined,
		)
	}

	return project
}

// Indentation-tolerant: only the anchor adapts.
const LAUNCH_ANCHOR = /^[ \t]*let delegate = ReactNativeDelegate\(\)/mu

const START = '    CampusIndex.start()\n'

/**
 * Hand the Spotlight index to the CampusAnswers module at launch.
 * Idempotent: prebuild runs this on an already-patched file whenever the native
 * project is regenerated in place.
 */
export function startCampusIndex(contents: string): string {
	if (contents.includes(START)) {
		return contents
	}
	let launch = LAUNCH_ANCHOR.exec(contents)
	if (!launch) {
		throw new Error(
			'with-app-intents: could not find `let delegate = ReactNativeDelegate()` in AppDelegate.swift. The Expo template moved it; update this plugin.',
		)
	}
	return contents.replace(launch[0], `${START}${launch[0]}`)
}

const withAppIntents: ConfigPlugin = (config) => {
	config = withXcodeProject(config, (mod) => {
		let {projectRoot, platformProjectRoot} = mod.modRequest
		let sourceDir = join(projectRoot, SOURCE_DIR)
		let files = existsSync(sourceDir)
			? readdirSync(sourceDir).filter((file) => file.endsWith('.swift'))
			: []
		if (files.length === 0) {
			throw new Error(`with-app-intents: there are no Swift files in ${SOURCE_DIR}.`)
		}
		mod.modResults = addAppIntents(mod.modResults, APP_TARGET, {
			files: files.sort(),
			projectPath: relative(platformProjectRoot, sourceDir),
		})
		return mod
	})
	return withAppDelegate(config, (mod) => {
		mod.modResults.contents = startCampusIndex(mod.modResults.contents)
		return mod
	})
}

export default withAppIntents
