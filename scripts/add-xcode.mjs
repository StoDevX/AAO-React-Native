#!/usr/bin/env node

// Adds an Xcode for Nix to build the iOS app with:
//
//   mise run add-xcode 27.3                       downloads it from Apple
//   mise run add-xcode ~/Downloads/Xcode_27.3.xip uses one already here
//
// x86sim does the downloading, and asks for an Apple ID whenever Apple has ended
// the last sign-in. A file already in the download folder is not fetched again,
// and either way x86sim checks Apple's signature on it. `--dir` says where the
// download goes. The file is then put in the Nix store, kept from Nix's garbage
// collector, and listed in nix/xcode.json, whose default stays as it is until
// someone changes it.
//
// Apple licenses Xcode to whoever downloads it: never push it, or what is built
// from it, to a public binary cache.

import {spawnSync} from 'node:child_process'
import {existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs'
import {homedir} from 'node:os'
import path from 'node:path'
import {parseArgs} from 'node:util'
import {REPO_ROOT} from './paths.mjs'
import {requestedXcode, withXcode} from './xcode-versions.mjs'

const XCODES = path.join(REPO_ROOT, 'nix/xcode.json')
const ROOTS = path.join(
	process.env.XDG_STATE_HOME ?? path.join(homedir(), '.local/state'),
	'all-about-olaf',
)

/** Runs a command, returning what it prints unless that goes to the terminal. */
function run(command, args, {stdout = 'pipe', env = {}} = {}) {
	let result = spawnSync(command, args, {
		cwd: REPO_ROOT,
		env: {...process.env, ...env},
		encoding: 'utf8',
		stdio: ['inherit', stdout, 'inherit'],
	})
	if (result.error) {
		throw result.error
	}
	if (result.status !== 0) {
		throw new Error(`${path.basename(command)} failed; see above`)
	}
	return result.stdout?.trim()
}

let build = (attribute) =>
	run('nix', ['build', '--no-link', '--print-out-paths', `.#ios.${attribute}`])

/** Runs x86sim's Apple Account commands, which may ask for a sign-in. */
function account(args, env = {}) {
	// Not its AppRun, which copies x86sim into the home folder first
	let x86sim = `${build('x86sim')}/usr/share/x86sim/payload/cli/x86sim`
	run(`${build('x86sim-env')}/bin/x86sim-env`, [x86sim, 'account', ...args], {
		stdout: 'inherit',
		env,
	})
}

function download({version, file}, directory) {
	let archive = path.join(directory, file)
	// x86sim gives a download its name only once it has all of it.
	if (!existsSync(archive)) {
		mkdirSync(directory, {recursive: true})
		// x86sim goes on to unpack Apple's simulator parts, which nothing here needs,
		// over those of whoever uses x86sim themselves. It has no option not to.
		let unneeded = mkdtempSync(path.join(directory, '.add-xcode-'))
		try {
			// Nix makes the SDK, and nothing here needs the device types.
			account(['download-xcode', version, '--dir', directory, '--no-setup', '--no-devicetypes'], {
				X86SIM_APPLESIM: path.join(unneeded, 'applesim'),
				X86SIM_DEVICEMODELS: path.join(unneeded, 'devicemodels'),
			})
		} catch (error) {
			// The archive is whole if it is there, whatever failed after it.
			if (!existsSync(archive)) {
				throw error
			}
		} finally {
			rmSync(unneeded, {recursive: true, force: true})
		}
	}
	return archive
}

process.on('uncaughtException', (error) => {
	console.error(error.message)
	process.exit(1)
})

let {values, positionals} = parseArgs({
	allowPositionals: true,
	options: {dir: {type: 'string', default: path.join(homedir(), 'Downloads')}},
})
// mise runs this in the repo, whatever folder it was asked from.
let from = process.env.MISE_ORIGINAL_CWD ?? process.cwd()
let wanted = requestedXcode(positionals[0])
let archive = wanted.path
	? path.resolve(from, wanted.path)
	: download(wanted, path.resolve(from, values.dir))

if (!existsSync(archive)) {
	throw new Error(`There is no ${archive}`)
}
account(['verify-xip', archive])

console.log(`Adding ${archive} to the Nix store…`)
let hash = run('nix', ['hash', 'file', '--type', 'sha256', archive])
let xcodes = withXcode(JSON.parse(readFileSync(XCODES, 'utf8')), wanted.version, {
	file: wanted.file,
	hash,
})
let stored = run('nix-store', ['--add-fixed', 'sha256', archive])
mkdirSync(ROOTS, {recursive: true})
run('nix-store', ['--realise', stored, '--add-root', path.join(ROOTS, wanted.file)])
writeFileSync(XCODES, `${JSON.stringify(xcodes, null, 2)}\n`)

console.log(`
Xcode ${wanted.version} is in nix/xcode.json. To try it:

  nix build '.#ios-with-xcode."${wanted.version}".simulator-app'

Once that works, make it the default there and commit the file. The archive
itself can go: Nix keeps its own copy, held by ${ROOTS}/${wanted.file}.`)
