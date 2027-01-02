import {describe, expect, jest, test} from '@jest/globals'
import {QueryClient, QueryObserver} from '@tanstack/react-query'

import {campusById} from '../../../campuses'
import {faqsFor, faqsOptionsFor, keys} from '../query'

const stolaf = campusById('edu.stolaf')
const carleton = campusById('edu.carleton')

/** A notice as `data/faqs.yaml` writes one, shown where `conditions` allow. */
const notice = (id: string, conditions?: unknown) => ({
	id,
	question: `Question ${id}`,
	answer: `Answer ${id}`,
	bannerTitle: `Banner ${id}`,
	bannerText: `Banner text ${id}`,
	conditions,
})

/** Both apps' notices, in one list. */
const LIST = {
	text: 'All About Olaf’s own text',
	faqs: [
		notice('olaf-only', {campus: 'edu.stolaf'}),
		notice('carls-only', {campus: 'edu.carleton'}),
		notice('everyone'),
	],
}

const ids = (data: {faqs: Array<{id: string}>}) => data.faqs.map((faq) => faq.id)

describe('one notices list for both apps', () => {
	test("St. Olaf's app shows its own notices and those for everyone", () => {
		expect(ids(faqsFor(LIST, stolaf))).toEqual(['olaf-only', 'everyone'])
	})

	test("Carleton's app shows its own notices and those for everyone", () => {
		expect(ids(faqsFor(LIST, carleton))).toEqual(['carls-only', 'everyone'])
	})

	test("keeps All About Olaf's free-form text out of CARLS", () => {
		expect(faqsFor(LIST, stolaf).legacyText).toBe('All About Olaf’s own text')
		expect(faqsFor(LIST, carleton).legacyText).toBe('')
	})

	test('shows no notices when the server sends none for the campus', () => {
		let answer = {faqs: [notice('olaf-only', {campus: 'edu.stolaf'})]}
		expect(faqsFor(answer, carleton)).toEqual({faqs: [], legacyText: ''})
	})

	test('shows nothing from an answer that is not a notices list', () => {
		expect(faqsFor(null, stolaf)).toEqual({faqs: [], legacyText: ''})
		expect(faqsFor({faqs: []}, stolaf)).toEqual({faqs: [], legacyText: ''})
	})
})

describe('where the notices come from', () => {
	test("both campuses read St. Olaf's server, so they share one cached list", () => {
		expect(faqsOptionsFor(stolaf).queryKey).toEqual(keys.forServer('edu.stolaf'))
		expect(faqsOptionsFor(carleton).queryKey).toEqual(keys.forServer('edu.stolaf'))
	})

	test('builds one options object per campus, so `select` keeps its identity', () => {
		expect(faqsOptionsFor(carleton)).toBe(faqsOptionsFor(carleton))
		expect(faqsOptionsFor(carleton)).not.toBe(faqsOptionsFor(stolaf))
	})
})

describe('how often the list is fetched', () => {
	/** Whether a screen opening on a list fetched `age` ago asks the server for it again. */
	function fetchesAgain(age: number): boolean {
		let client = new QueryClient()
		let options = faqsOptionsFor(stolaf)
		client.setQueryData(options.queryKey, LIST, {updatedAt: Date.now() - age})
		let queryFn = jest.fn(() => Promise.resolve(LIST))

		let unsubscribe = new QueryObserver(client, {...options, queryFn}).subscribe(jest.fn())
		unsubscribe()
		client.clear()

		return queryFn.mock.calls.length > 0
	}

	test('reuses a list fetched minutes ago', () => {
		expect(fetchesAgain(5 * 60 * 1000)).toBe(false)
	})

	test('fetches again once the list is over an hour old', () => {
		expect(fetchesAgain(61 * 60 * 1000)).toBe(true)
	})
})

describe('a campus without an faqs section', () => {
	let bare = {...stolaf, faqs: undefined}

	test('shows no notices and no free-form text', () => {
		expect(faqsFor(LIST, bare)).toEqual({faqs: [], legacyText: ''})
	})
})
