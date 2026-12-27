import assert from 'node:assert/strict'
import {describe, test} from 'node:test'

import {precompiledPods, precompiledProblem} from './check-precompiled-pods.mjs'

const BLUE = '\u001B[34m'
const GREEN = '\u001B[32m'
const RESET = '\u001B[0m'

/** A pod install log whose summary lists `pods`, coloured as CocoaPods prints it. */
function log(...pods) {
	return [
		`${BLUE}[Expo-precompiled] ${RESET}RNReanimated: building from source (prebuilt tarball not found)`,
		`${BLUE}[Expo-precompiled] ${RESET}Precompiled modules:`,
		...pods.map((pod) => `${BLUE}[Expo-precompiled] ${RESET}  📦 ${GREEN}${pod}${RESET} (1.0.0)`),
		`${BLUE}[Expo-precompiled] ${RESET}  ⚠️  RNScreens (4.30.0) (prebuilt tarball not found)`,
		`${BLUE}[Expo-precompiled] ${RESET}      ∟ SDWebImage.xcframework (5.21.6)`,
		'✔ Installed CocoaPods',
	].join('\n')
}

describe('precompiledPods', () => {
	test('reads the summary, leaving out pods built from source and their frameworks', () => {
		assert.deepEqual(precompiledPods(log('ExpoFont', 'RNWorklets')), ['ExpoFont', 'RNWorklets'])
	})

	test('is null for a log with no summary', () => {
		assert.equal(precompiledPods('✔ Installed CocoaPods'), null)
	})
})

describe('precompiledProblem', () => {
	const NAMES = ['RNReanimated', 'RNWorklets']

	test('finds nothing wrong when every pod came precompiled', () => {
		assert.equal(precompiledProblem(log('RNWorklets', 'RNReanimated'), NAMES), null)
	})

	test('names only the pod that is missing', () => {
		let problem = precompiledProblem(log('RNWorklets'), NAMES)
		assert.match(problem, /^Not precompiled: RNReanimated\./u)
	})

	test('does not take a longer name for the pod', () => {
		assert.match(
			precompiledProblem(log('RNReanimated', 'RNWorkletsExtra'), NAMES),
			/^Not precompiled: RNWorklets\./u,
		)
	})

	test('fails a log with no summary rather than passing it', () => {
		assert.match(precompiledProblem('', NAMES), /no summary/u)
	})
})
