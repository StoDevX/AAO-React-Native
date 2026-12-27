import * as Sentry from '@sentry/react-native'
import {configureCampusAnswers} from '@frogpond/campus-answers'
import type {CampusAnswersConfiguration} from '@frogpond/campus-answers'
import {timezone} from '@frogpond/constants'
import {isChaos, isUITesting} from '@frogpond/launch-arguments'

import type {CampusDefinition, CampusId} from '../../campuses'
import {savedServersApplied} from '../../init/api'
import {apiUrl} from '../../lib/api-url'
import {currentCampus, useCampusStore} from '../campus/store'
import {sectionServer} from '../campus/section-server'

/**
 * What Siri needs to answer for `campus` with the app closed: where each feed
 * it reads is. Null for a campus made up for testing, whose data is in this
 * bundle and not on a server.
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

async function pushCampus(): Promise<void> {
	// Until the saved campus loads, the store holds only the build's default.
	let {campus, hydrated} = useCampusStore.getState()
	if (!hydrated || campus === null) {
		return
	}
	try {
		await savedServersApplied
		await configureCampusAnswers(campusAnswersFor(currentCampus()))
	} catch (error) {
		// Siri keeps the answer it had; nothing on screen depends on it.
		Sentry.captureException(error)
	}
}

/**
 * Keep Siri and Spotlight on the campus the app is for: once it has loaded, on
 * each launch, and whenever it changes. A UI test or chaos run leaves them
 * alone, as its campus is only the test's.
 *
 * Returns a function that stops it, or undefined where it never started.
 */
export function startCampusAnswersSync(): (() => void) | undefined {
	if (isUITesting || isChaos) {
		return undefined
	}
	void pushCampus()
	return useCampusStore.subscribe((state, previous) => {
		if (state.campus !== previous.campus || state.hydrated !== previous.hydrated) {
			void pushCampus()
		}
	})
}
