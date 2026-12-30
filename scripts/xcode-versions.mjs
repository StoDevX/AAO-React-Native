/**
 * What add-xcode.mjs decides, apart from the download and the Nix store: which
 * Xcode was asked for, and what nix/xcode.json should then say.
 */

import path from 'node:path'

/** A version to download, or an archive already here, from the command line. */
export function requestedXcode(argument) {
	if (!argument) {
		throw new Error('Name an Xcode: a version such as 27.3, or the path of its .xip')
	}
	if (/^\d+(\.\d+)*$/u.test(argument)) {
		return {version: argument, file: `Xcode_${argument}.xip`}
	}
	if (argument.endsWith('.aea')) {
		throw new Error(
			`${argument}: x86sim cannot unpack an .aea. Xcode 27.3 is the last that Apple offers as a .xip`,
		)
	}
	let [file, version] = path.basename(argument).match(/^Xcode_(\d+(?:\.\d+)*)\.xip$/u) ?? []
	if (!file) {
		throw new Error(`${argument} is neither a version nor an archive named as Apple names them`)
	}
	return {version, file, path: argument}
}

/** nix/xcode.json with a version added. The default stays as it is. */
export function withXcode(xcodes, version, entry) {
	let known = xcodes.versions[version]
	if (known && known.hash !== entry.hash) {
		throw new Error(
			`Xcode ${version} is ${known.hash} in nix/xcode.json, but this file is ${entry.hash}`,
		)
	}
	return {...xcodes, versions: {...xcodes.versions, [version]: entry}}
}
