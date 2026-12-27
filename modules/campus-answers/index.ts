import {NativeModule, requireOptionalNativeModule} from 'expo-modules-core'

/**
 * Which campus Siri answers for, and where its data is. A feature the campus
 * does not have is null. CampusStore.swift reads these; its comments say how.
 */
export type CampusAnswersConfiguration = {
	/** The campus's id, such as `edu.stolaf`. */
	campus: string
	/** The campus's time zone, such as `America/Chicago`. */
	timeZone: string
	/** The hours with no break applied. */
	hours: string | null
	/** When the breaks are; a campus that keeps none may answer 404. */
	breaks: string | null
	dictionary: string | null
	buses: string | null
	/** The bus stop on campus, which a trip starts from unless one is named. */
	homeStop: string | null
}

declare class CampusAnswersModule extends NativeModule {
	configure(configuration: CampusAnswersConfiguration | null): Promise<void>
}

/** Absent on Android, which has no Siri. */
const CampusAnswers = requireOptionalNativeModule<CampusAnswersModule>('CampusAnswers')

/**
 * Point Siri and Spotlight at a campus, or at none. The phone keeps the
 * answer for when the app is closed, and brings Spotlight up to date with the
 * campus's places, words and bus stops before this resolves.
 */
export async function configureCampusAnswers(
	configuration: CampusAnswersConfiguration | null,
): Promise<void> {
	await CampusAnswers?.configure(configuration)
}
