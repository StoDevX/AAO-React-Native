import {configureCampusAnswers} from '@frogpond/campus-answers'

import {campusById} from '../../../campuses'
import {useCampusStore} from '../../campus/store'
import {campusAnswersFor, startCampusAnswersSync} from '../sync'

jest.mock('@sentry/react-native', () => ({captureException: jest.fn()}))
// Jest's stand-in says a UI test is running, when the sync stays out of the way.
jest.mock('@frogpond/launch-arguments', () => ({
	isUITesting: false,
	isChaos: false,
	uiTestCampus: null,
	fixtureMode: 'live',
}))

let mockConfigure = jest.mocked(configureCampusAnswers)
let pushedCampuses = () => mockConfigure.mock.calls.map(([configuration]) => configuration?.campus)
let settle = () => new Promise((resolve) => setImmediate(resolve))

describe('campusAnswersFor', () => {
	test('addresses each feed on the campus’s own server', () => {
		expect(campusAnswersFor(campusById('edu.stolaf'))).toStrictEqual({
			campus: 'edu.stolaf',
			timeZone: 'America/Chicago',
			hours: 'https://stolaf.frogpond.tech/v1/spaces/hours?breaks=none',
			breaks: 'https://stolaf.frogpond.tech/v1/breaks',
			dictionary: 'https://stolaf.frogpond.tech/v1/dictionary',
			buses: 'https://stolaf.frogpond.tech/v1/transit/bus',
			homeStop: 'St. Olaf College',
		})
	})

	test('leaves out a feature the campus does not have', () => {
		let {transit: _transit, ...withoutBuses} = campusById('edu.stolaf')
		let configuration = campusAnswersFor(withoutBuses)
		expect(configuration?.buses).toBeNull()
		expect(configuration?.homeStop).toBeNull()
	})

	test('has nothing to answer from for a campus with no server', () => {
		expect(campusAnswersFor(campusById('example.college'))).toBeNull()
	})
})

describe('startCampusAnswersSync', () => {
	beforeEach(() => {
		mockConfigure.mockClear()
		useCampusStore.setState({campus: 'edu.stolaf', hydrated: true})
	})

	test('waits for the saved campus, so the default is never pushed over it', async () => {
		useCampusStore.setState({hydrated: false})
		let stop = startCampusAnswersSync()
		await settle()
		expect(pushedCampuses()).toStrictEqual([])

		useCampusStore.setState({campus: 'edu.carleton', hydrated: true})
		await settle()
		expect(pushedCampuses()).toStrictEqual(['edu.carleton'])
		stop?.()
	})

	test('follows a switch of campus until stopped', async () => {
		let stop = startCampusAnswersSync()
		await settle()
		useCampusStore.setState({campus: 'edu.carleton'})
		await settle()
		stop?.()
		useCampusStore.setState({campus: 'edu.stolaf'})
		await settle()
		expect(pushedCampuses()).toStrictEqual(['edu.stolaf', 'edu.carleton'])
	})
})
