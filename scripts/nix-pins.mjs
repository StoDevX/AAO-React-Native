/**
 * What update-nix-pins.mjs decides, apart from the files and Nix builds it
 * reads: which versions the app's lockfiles ask for, and what a build says of
 * a hash.
 */

/**
 * Whether an entry of nix/pins.json is for what is `wanted`, with its hash.
 * The hash is blank while Nix works it out, and stays so if that is cut short.
 */
export function isPinned({hash, ...pin}, wanted) {
	return hash !== '' && Object.entries(wanted).every(([key, value]) => pin[key] === value)
}

/** The version of a package that the app itself asks for in pnpm-lock.yaml. */
export function installedVersion(lockfile, name) {
	let {dependencies = {}, devDependencies = {}} = lockfile.importers['.']
	let found = dependencies[name] ?? devDependencies[name]
	if (!found) {
		throw new Error(`pnpm-lock.yaml: the app does not ask for ${name}`)
	}
	return found.version.replace(/\(.*$/u, '')
}

function matchOrThrow(text, pattern, message) {
	let match = text.match(pattern)
	if (!match) {
		throw new Error(message)
	}
	return match.slice(1)
}

/** From react-native's sdks/hermes-engine/version.properties. */
export function hermesVersion(properties) {
	let [version] = matchOrThrow(
		properties,
		/^HERMES_VERSION_NAME=(.+)$/mu,
		'react-native no longer names its Hermes in version.properties',
	)
	return version.trim()
}

/** From @sentry/react-native's RNSentry.podspec. */
export function sentryCocoaVersion(podspec) {
	let [version] = matchOrThrow(
		podspec,
		/^\s*sentry_cocoa_version = '([^']+)'/mu,
		'RNSentry.podspec no longer names its sentry-cocoa',
	)
	return version
}

/** The Swift packages in an Expo module's spm.config.json, by product. */
export function swiftPackageVersions(config) {
	let packages = config.products.flatMap((product) => product.spmPackages ?? [])
	return Object.fromEntries(
		packages.map(({productName, version}) => {
			if (!version.exact) {
				throw new Error(`spm.config.json gives no exact version of ${productName}`)
			}
			return [productName, version.exact]
		}),
	)
}

/**
 * The Swift packages whose commit in Package.resolved is not the one Nix has.
 * One added or removed needs more than a new commit and hash, so it throws.
 */
export function staleSwiftPackages(resolved, dependencies) {
	let locked = new Map(dependencies.map((entry) => [entry.packageRef.identity, entry]))
	let pinned = new Set(resolved.pins.map((pin) => pin.identity))

	let added = [...pinned].filter((identity) => !locked.has(identity))
	let removed = [...locked.keys()].filter((identity) => !pinned.has(identity))
	if (added.length > 0 || removed.length > 0) {
		throw new Error(
			`nix/ios/locks/app.json needs these Swift packages added (${added.join(', ') || 'none'}) and removed (${removed.join(', ') || 'none'}) by hand`,
		)
	}

	return resolved.pins.flatMap(({identity, state}) => {
		let {revision, version} = locked.get(identity).state.checkoutState
		return revision === state.revision
			? []
			: [{identity, from: version, revision: state.revision, version: state.version}]
	})
}

/** Where a Package.swift downloads one of its frameworks from. */
export function binaryTarget(manifest, name) {
	let [url, checksum] = matchOrThrow(
		manifest,
		new RegExp(`name:\\s*"${name}",\\s*url:\\s*"([^"]+)",\\s*checksum:\\s*"([^"]+)"`, 'u'),
		`Package.swift has no binary target ${name}`,
	)
	return {url, checksum}
}

/** The right hash, from the log of a build that was given a blank one. */
export function reportedHash(log) {
	let found = [...log.matchAll(/^\s*got:\s+(sha\d+-\S+)$/gmu)].map(([, hash]) => hash)
	if (found.length > 1) {
		throw new Error(`Nix reported two hashes where one was blank:\n${log}`)
	}
	if (found.length === 0) {
		throw new Error(`Nix failed before it reported a hash:\n${log}`)
	}
	return found[0]
}
