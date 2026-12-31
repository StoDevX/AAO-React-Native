// First, so a chaos run wraps fetch before anything can fetch.
import '../source/init/chaos'

// initialization
import '../source/init/constants'
import '../source/init/logbox'
import '../source/init/moment'
import * as sentryInit from '../source/init/sentry'
import {IS_REPORTING_BUILD} from '../source/init/reporting-build'
import '../source/init/api'
import {queryClient, persistOptions} from '../source/init/tanstack-query'
import {useScreenViews} from '../source/features/telemetry/use-screen-views'
import {watchQueryFailures} from '../source/features/telemetry/query-failures'
import {track} from '../source/features/telemetry/track'
import {startQuickActionSync} from '../source/features/quick-actions/sync'
import {startCampusAnswersSync} from '../source/features/campus-answers/sync'
import {startFloatingButtonSync} from '../source/features/developer/floating-button'
import {reportLaunch} from '../source/features/customize/telemetry'

import * as React from 'react'
import {PersistGate} from 'redux-persist/integration/react'
import {Provider as ReduxProvider} from 'react-redux'
import {PersistQueryClientProvider} from '@tanstack/react-query-persist-client'
import {store, persistor} from '../source/redux'
import {ChaosGuard} from '../source/chaos/guard'
import {registerNavigationContainer} from '../source/lib/sheet-dismissal'
import {navigationGuard} from '../source/lib/navigation-guard-install'
import {LightTheme, DarkTheme} from '@frogpond/app-theme'
import {ThemeProvider} from 'expo-router/react-navigation'
import {Stack, useNavigationContainerRef} from 'expo-router'
import * as Sentry from '@sentry/react-native'

import {LoadingView} from '@frogpond/notice'
import {Platform, StatusBar, useColorScheme} from 'react-native'

import {RootErrorBoundary} from '../source/components/root-error-boundary'
import {ScreenErrorFallback} from '../source/components/screen-error-boundary'
import {SHEET_RESTING_FRACTION} from '../source/lib/constants'
import {
	RadioHost,
	RadioNowPlayingSheet,
	ShowRemindersHost,
} from '../source/features/streaming/radio'
import {useUITestReset} from '../source/lib/uitest-reset'
import {useCampusStore} from '../source/features/campus/store'
import {CampusPicker} from '../source/features/campus/campus-picker'
import {uiCase} from '../source/lib/ui-case'

/**
 * How every detail sheet in the app presents: a building's hours, a dictionary
 * entry, an Important Contact, a dish's nutrition, an event. One object rather
 * than one per route, so the screens cannot drift apart — two sheets stopping
 * at different heights, or dimming differently, reads as an accident rather
 * than a decision.
 *
 * `headerShown: false` because each of these routes nests a stack of its own
 * to draw its header inside the sheet. A header drawn by this stack instead is
 * a translucent large title with no opaque backing, so within a form sheet its
 * blur samples through and paints whatever sits behind the sheet across the
 * title.
 *
 * `sheetLargestUndimmedDetentIndex: 'none'` rather than `'last'`: whatever is
 * behind has nothing worth touching while a sheet is up, and an undimmed
 * detent lets UIKit pass taps through to it — a second tap on another row or
 * tile would push a second sheet on top of the first.
 *
 * The upper detent is a shade under 1 so the sheet keeps the inset that tells
 * a reader it is a sheet at all.
 */
const IOS_DETAIL_SHEET: React.ComponentProps<typeof Stack.Screen>['options'] = {
	presentation: 'formSheet',
	headerShown: false,
	sheetAllowedDetents: [SHEET_RESTING_FRACTION, 0.999],
	sheetGrabberVisible: true,
	sheetLargestUndimmedDetentIndex: 'none',
}

/**
 * The same routes on Android, as full screens pushed onto the stack, each with
 * a top app bar drawn by its own nested stack: a back arrow, its title, and
 * its actions at the trailing edge.
 *
 * Not a bottom sheet. react-native-screens' Android `formSheet` is a Material
 * `BottomSheetBehavior` that draws no header and cannot host a nested stack,
 * and every one of these routes nests one -- for a title, for actions, and in
 * most for screens pushed inside it (an entry's editor, a building's problem
 * report, the app-icon gallery). Presented as a sheet, the nested stack never
 * appears and the reader sees only the dimmed screen behind. Material keeps
 * bottom sheets for supplementary content besides, not for flows with their
 * own app bar and further screens, which Android pushes as screens.
 */
const ANDROID_DETAIL_SCREEN: React.ComponentProps<typeof Stack.Screen>['options'] = {
	headerShown: false,
}

/** How this platform presents those detail routes. */
const DETAIL_SHEET = Platform.OS === 'android' ? ANDROID_DETAIL_SCREEN : IOS_DETAIL_SHEET

/**
 * Keeps the home screen beneath whatever a cold-start deep link opens, so
 * Back from, say, `/calendar` lands on Home rather than on nothing.
 */
export const unstable_settings = {
	anchor: 'index',
}

function RootLayout(): React.ReactNode {
	const scheme = useColorScheme()
	const theme = scheme === 'dark' ? DarkTheme : LightTheme
	const statusBarStyle = scheme === 'dark' ? 'light-content' : 'dark-content'
	const navigationContainerRef = useNavigationContainerRef()
	// A build with no default campus asks which one before any screen that reads it.
	const campus = useCampusStore((state) => state.campus)
	const campusHydrated = useCampusStore((state) => state.hydrated)
	useScreenViews()
	React.useEffect(
		() => navigationContainerRef.addListener('state', navigationGuard.stateChanged),
		[navigationContainerRef],
	)
	React.useEffect(() => {
		registerNavigationContainer(navigationContainerRef)
		return () => registerNavigationContainer(undefined)
	}, [navigationContainerRef])
	React.useEffect(() => watchQueryFailures(queryClient.getQueryCache(), track), [])
	React.useEffect(() => startQuickActionSync(), [])
	React.useEffect(() => startCampusAnswersSync(), [])
	React.useEffect(() => startFloatingButtonSync(), [])
	React.useEffect(() => {
		void reportLaunch()
	}, [])

	React.useEffect(() => {
		if (!IS_REPORTING_BUILD) {
			return
		}

		sentryInit.navigationIntegration.registerNavigationContainer(navigationContainerRef)
		Sentry.appLoaded()
		// oxlint-disable-next-line react/exhaustive-deps
	}, [])

	return (
		<ReduxProvider store={store}>
			<PersistGate loading={<LoadingView text="Loading App..." />} persistor={persistor}>
				<PersistQueryClientProvider client={queryClient} persistOptions={persistOptions}>
					<ThemeProvider value={theme}>
						<StatusBar barStyle={statusBarStyle} />
						<ChaosGuard>
							{/* Before the stack, so its hidden player sits beneath every screen. */}
							<RadioHost />
							<RadioNowPlayingSheet />
							<ShowRemindersHost />
							{/* A screen that fails to render shows ScreenErrorFallback in its own place,
							    so the stack, its headers, and every other screen carry on. Expo Router
							    wraps each screen, nested stacks' included, in a boundary of its own. */}
							{campus === null ? (
								campusHydrated ? (
									<CampusPicker />
								) : (
									<LoadingView text="Loading App..." />
								)
							) : (
								<Stack
									screenOptions={{headerBackButtonDisplayMode: 'minimal'}}
									unstable_screenErrorBoundary={ScreenErrorFallback}
								>
									<Stack.Screen name="menus" options={{title: 'Menus', headerTransparent: false}} />
									<Stack.Screen name="menu-item-detail" options={DETAIL_SHEET} />
									<Stack.Screen
										name="streaming-media"
										options={{title: uiCase('Streaming Media'), headerTransparent: false}}
									/>
									<Stack.Screen
										name="edu.carleton/convocations"
										options={{title: 'Convocations'}}
									/>
									{/* No large title: the front page draws the paper's name in the bar, in its serif,
								    and a large title would show the plain name until the page scrolled. Each
								    paper's front page titles itself. */}
									<Stack.Screen name="newspaper/index" options={{title: ''}} />
									{/* A series thumbnail opens another story over the one being read.
								    Keyed by the story and the row that opened it, a tap always opens
								    a fresh screen: an unkeyed route would swap the params of the
								    story on top, and one keyed by story alone would move a story
								    already open further down to the top, and either way Back would
								    not retrace the reader's steps. A second tap on the same thumbnail
								    finds the screen the first one opened, so it adds no duplicate. */}
									<Stack.Screen
										dangerouslySingular={(_name, params) =>
											`${params.id ?? ''}:${params.from ?? ''}`
										}
										name="newspaper/story"
										options={{title: ''}}
									/>
									{/* Over the story, not in place of it, so a drag that closes the viewer
								    shows the story through its fading black. */}
									<Stack.Screen
										name="newspaper/image"
										options={{presentation: 'transparentModal', headerShown: false}}
									/>
									<Stack.Screen
										name="news"
										options={{title: 'News', headerLargeTitleEnabled: true}}
									/>
									<Stack.Screen name="transit" options={{title: 'Transit'}} />
									<Stack.Screen name="transit/line" options={DETAIL_SHEET} />
									<Stack.Screen name="hours" />
									<Stack.Screen name="hours/all-spaces" />
									<Stack.Screen name="hours/detail" options={DETAIL_SHEET} />
									<Stack.Screen name="dictionary/entry" options={DETAIL_SHEET} />
									{/* A department opens a fresh copy of the Directory over the landing.
								    Keyed by the search it shows, navigating to a different one pushes
								    it, where an unkeyed route would only swap the params of the
								    Directory already on top; navigating to the same one still
								    refuses a duplicate. */}
									<Stack.Screen
										dangerouslySingular={(_name, params) =>
											`${params.queryType ?? ''}:${params.queryParam ?? ''}`
										}
										name="directory/index"
									/>
									{/* Keyed by the contact, so a tap on another contact's tile opens a sheet of
								    its own. Unkeyed, the tap reuses a sheet still on its way out, and the
								    new contact leaves with it. */}
									<Stack.Screen
										dangerouslySingular={(_name, params) => String(params.title ?? '')}
										name="directory/named"
										options={DETAIL_SHEET}
									/>
									<Stack.Screen name="map" />
									<Stack.Screen name="balances/index" options={{title: 'Balances'}} />
									<Stack.Screen name="calendar/event" options={DETAIL_SHEET} />
									<Stack.Screen
										name="calendar"
										options={{title: 'Calendar', headerLargeTitleEnabled: true}}
									/>
									<Stack.Screen name="customize" options={DETAIL_SHEET} />
									<Stack.Screen name="newspaper/customize" options={DETAIL_SHEET} />
									<Stack.Screen name="report-problem" options={{presentation: 'modal'}} />
									<Stack.Screen name="feature-requests" options={{headerShown: false}} />
								</Stack>
							)}
						</ChaosGuard>
					</ThemeProvider>
				</PersistQueryClientProvider>
			</PersistGate>
		</ReduxProvider>
	)
}

/**
 * Outside `RootLayout` so that a failure anywhere in it, in its own hooks or
 * in the radio's player beside the screens, ends at the error screen and not
 * at a blank one.
 */
function GuardedRootLayout(): React.ReactNode {
	if (useUITestReset()) {
		return null
	}

	return (
		<RootErrorBoundary>
			<RootLayout />
		</RootErrorBoundary>
	)
}

export default Sentry.wrap(GuardedRootLayout)
