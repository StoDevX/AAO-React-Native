import * as Sentry from '@sentry/react-native'
import {configureCampusAnswers} from '@frogpond/campus-answers'
import type {CampusAnswersConfiguration} from '@frogpond/campus-answers'
import {timezone} from '@frogpond/constants'
import {clientFor} from '@frogpond/api'
import {isChaos, isUITesting, syncsCampusAnswers} from '@frogpond/launch-arguments'
import {Directory, File, Paths} from 'expo-file-system'

import type {CampusDefinition, CampusId} from '../../campuses'
import {savedServersApplied} from '../../init/api'
import {apiUrl} from '../../lib/api-url'
import {currentCampus, useCampusStore} from '../campus/store'
import {sectionServer} from '../campus/section-server'

/**
 * What Siri needs to answer for `campus` with the app closed: where each feed
 * it reads is. Null for a campus made up for testing, whose data is in this
 * bundle and not on a server; `fixtureCampusAnswersFor` answers for that one.
 */
export function campusAnswersFor(campus: CampusDefinition): CampusAnswersConfiguration | null {
	if (campus.devOnly) {
		return null
	}

	let address = (section: {server?: CampusId} | undefined, href: string): string | null =>
		section ? apiUrl(sectionServer(campus.id, section), href) : null

	return {
		campus: campus.id,
		timeZone: timezone(),
		// The usual hours and the break calendar apart, since a saved copy of
		// today's hours would be wrong once a break begins or ends.
		hours: address(campus.hours, 'spaces/hours?breaks=none'),
		breaks: address(campus.hours, 'breaks'),
		dictionary: address(campus.dictionary, 'dictionary'),
		buses: address(campus.transit, 'transit/bus'),
		homeStop: campus.transit?.homeStop ?? null,
	}
}

/**
 * The same for a campus with no server, whose every answer is a fixture in
 * this bundle. Siri's Swift fetches for itself and cannot read those, so each
 * feed is fetched here, where the fixtures answer, and written to a file for
 * it to fetch. The fixtures keep no break calendar.
 */
async function fixtureCampusAnswersFor(
	campus: CampusDefinition,
): Promise<CampusAnswersConfiguration> {
	let directory = new Directory(Paths.document, 'campus-answers')
	directory.create({intermediates: true, idempotent: true})

	let copy = async (
		section: {server?: CampusId} | undefined,
		href: string,
	): Promise<string | null> => {
		if (!section) {
			return null
		}
		let body = await clientFor(sectionServer(campus.id, section)).get(href).text()
		let file = new File(directory, `${href.replaceAll('/', '-')}.json`)
		await file.write(body)
		return file.uri
	}

	return {
		campus: campus.id,
		timeZone: timezone(),
		hours: await copy(campus.hours, 'spaces/hours'),
		breaks: null,
		dictionary: await copy(campus.dictionary, 'dictionary'),
		buses: await copy(campus.transit, 'transit/bus'),
		homeStop: campus.transit?.homeStop ?? null,
	}
}

async function pushCampus(): Promise<void> {
	// Until the saved campus loads, the store holds only the build's default.
	let {campus, hydrated} = useCampusStore.getState()
	if (!hydrated || campus === null) {
		return
	}
	try {
		await savedServersApplied
		let definition = currentCampus()
		if (isUITesting) {
			// iOS starts the app for Siri with no arguments, so that launch has
			// to find the test's campus saved, or it opens on the build's own.
			useCampusStore.getState().setCampus(definition.id)
		}
		let configuration = definition.api.fixtureServer
			? await fixtureCampusAnswersFor(definition)
			: campusAnswersFor(definition)
		// Writing the fixtures takes a moment. A campus picked meanwhile has a
		// push of its own, which this one must not land after.
		if (useCampusStore.getState().campus !== definition.id) {
			return
		}
		await configureCampusAnswers(configuration)
	} catch (error) {
		// Siri keeps the answer it had; nothing on screen depends on it.
		Sentry.captureException(error)
	}
}

/**
 * Keep Siri and Spotlight on the campus the app is for: once it has loaded, on
 * each launch, and whenever it changes. A UI test or chaos run leaves them
 * alone, as its campus is only the test's, unless the test is of Siri's
 * answers and asks with `--sync-campus-answers`.
 *
 * Returns a function that stops it, or undefined where it never started.
 */
export function startCampusAnswersSync(): (() => void) | undefined {
	if (isChaos || (isUITesting && !syncsCampusAnswers)) {
		return undefined
	}
	void pushCampus()
	return useCampusStore.subscribe((state, previous) => {
		if (state.campus !== previous.campus || state.hydrated !== previous.hydrated) {
			void pushCampus()
		}
	})
}
