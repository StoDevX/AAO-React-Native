import {clearAsyncStorage} from './storage'
import {persister, queryClient, stopSavingCache} from '../init/tanstack-query'
import {dropDatabase} from '../database/client'
import {persistor} from '../redux'

/**
 * Deletes what the app keeps between launches: the query cache, AsyncStorage
 * and the database. Used by `refreshApp` and by the UI tests' reset between
 * tests, each of which restarts the JavaScript afterwards.
 */
export async function clearStoredData(): Promise<void> {
	// Redux-persist writes a change on a later tick, so a setting changed just
	// before this would land after the wipe and survive it. Stop queueing
	// writes first, so nothing changed during the flush is queued behind it,
	// then write what is already pending.
	persistor.pause()
	await persistor.flush()

	// Stop saving the query cache, then empty it and delete what is already
	// written. Wiping storage alone leaves a throttled save waiting, which would
	// restore the data we just cleared.
	stopSavingCache()
	queryClient.clear()
	await persister.removeClient()

	// Clear AsyncStorage
	await clearAsyncStorage()

	// Drop the calendar database. It would otherwise survive as the only
	// remaining copy of data the rest of this function just wiped.
	dropDatabase()
}
