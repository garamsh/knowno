import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'account/account.dart';
import 'assistant/assistant.dart';
import 'database/database.dart';
import 'deck/deck.dart';
import 'design/keyboard_dismissal.dart';
import 'design/theme.dart';
import 'design/theme_choice.dart';
import 'home/home.dart';
import 'l10n/app_localizations.dart';
import 'media/media.dart';
import 'photo_import/photo_import.dart';
import 'refinement/refinement.dart';
import 'sharing/sharing.dart';
import 'study/study.dart';
import 'sync/sync.dart';

/// The composition site: the one place that constructs the application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scheduler = await Scheduler.load();
  // After the engine library, which the parser is in too.
  installMarkupEngine(const BridgeMarkupEngine());
  final retryAfter = RetryAfterClient(http.Client());
  final account = await connectAccount(
    accountDefines(),
    httpClient: retryAfter,
  );
  final package = await PackageInfo.fromPlatform();
  final support = await getApplicationSupportDirectory();
  final preferences = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        ...themeStorageKeys,
        ...photoImportStorageKeys,
        ...studyStorageKeys,
        ...deckStorageKeys,
        ...assistantStorageKeys,
      },
    ),
  );
  runApp(
    composeApp(
      driftDatabase(name: 'smartman'),
      scheduler,
      account.service,
      connectSyncServer(account),
      preferences,
      switch (account.client) {
        final client? => HttpExtractionClient(
          http.Client(),
          functionUrl: extractCardsUrl(client.rest.url),
          accessToken: () async => client.auth.currentSession?.accessToken,
          readAllowance: () => client.rpc<Object?>('extraction_allowance'),
          readRereadAllowance: (sets) => client.rpc<Object?>(
            'reread_allowance',
            params: {'set_ids': sets},
          ),
        ),
        null => null,
      },
      FileImportJobStore(Directory('${support.path}/photo_import')),
      switch (account.client) {
        final client? => SupabaseSharingServer(client),
        null => null,
      },
      DeviceReachability(),
      switch (account.client) {
        final client? => SupabaseMediaServer(client),
        null => const UnavailableMediaServer(),
      },
      Directory('${support.path}/media'),
      package.version,
      serverWait: () => retryAfter.remaining,
      plans: switch (account.client) {
        final client? => SupabasePlanServer.of(client),
        null => null,
      },
      aiConnections: switch (account.client) {
        final client? => SupabaseAiConnectionsServer.of(client),
        null => null,
      },
      purchases: connectPurchases(accountDefines()),
      refiner: switch (account.client) {
        final client? => HttpRefineClient(
          http.Client(),
          functionUrl: refineUrl(client.rest.url),
          accessToken: () async => client.auth.currentSession?.accessToken,
          readAllowance: (sets) => client.rpc<Object?>(
            'refinement_allowance',
            params: {'set_ids': sets},
          ),
          newId: const Uuid().v7,
        ),
        null => null,
      },
      assistant: switch (account.client) {
        final client? => HttpAssistantClient(
          http.Client(),
          functionUrl: assistantUrl(client.rest.url),
          accessToken: () async => client.auth.currentSession?.accessToken,
          readAllowance: () => client.rpc<Object?>('assistant_allowance'),
          storePhoto: SupabasePhotoStore(client).store,
          timeZone: deviceTimeZone,
        ),
        null => null,
      },
    ),
  );
}

/// Constructs the application over the database [executor] opens, scheduling
/// with the loaded [scheduler], signing in through [account], syncing with
/// [server], keeping the theme choice and whether photo import's and the
/// study screen's coaches have shown in [preferences], extracting cards from
/// photos through [extraction], whose absence hides photo import, keeping a
/// photo import's photos and cards in [jobStore] until it is saved, and sharing
/// decks through [sharing] while [reachability] says the device is online;
/// without [sharing] the app offers no sharing. Decks' images are kept in
/// [mediaDirectory] and stored through [mediaServer]. The account screen names
/// the app's [version]. Chats with 말랑이 go through [assistant], whose
/// absence hides the past conversation too, and are kept in [preferences] until
/// the account signs out. Cards a photo import made are refined through
/// [refiner], whose absence offers no refining. The plan is read from [plans],
/// the AI connections from [aiConnections], and 플러스 is bought through [purchases]; without them the app reads no plan
/// and says purchases are not ready. Sync starts at once, and starts no run by
/// itself while [serverWait] is above zero.
Widget composeApp(
  QueryExecutor executor,
  Scheduler scheduler,
  AccountService account,
  SyncServer server,
  SharedPreferencesWithCache preferences,
  ExtractionClient? extraction,
  ImportJobStore jobStore,
  SharingServer? sharing,
  Reachability reachability,
  MediaServer mediaServer,
  Directory mediaDirectory,
  String version, {
  Duration Function()? serverWait,
  AssistantClient? assistant,
  RefineClient? refiner,
  PlanServer? plans,
  AiConnectionsServer? aiConnections,
  PurchaseStore? purchases,
}) {
  final database = AppDatabase(executor);
  const uuid = Uuid();
  final media = MediaStore(
    database,
    mediaServer,
    directory: mediaDirectory,
    clock: DateTime.now,
    newId: uuid.v7,
  );
  final deckRepository = DeckRepository(
    database,
    clock: DateTime.now,
    newId: uuid.v7,
    media: media,
  );
  final studyRepository = StudyRepository(database, newId: uuid.v7);
  final pdfs = DevicePdfSource(preferences);
  final syncStore = SyncStore(
    database,
    scheduler,
    clock: DateTime.now,
    // The theme and the like are the device's, and stay. The labels are kept
    // nowhere else, so they wait for their account's return.
    clearRest: ({deleted}) async {
      if (deleted != null) await deleteLabelPresets(preferences, deleted.value);
      await preferences.remove(photoImportFormsKey);
      media.clear();
      // Last, so a file that cannot be deleted leaves nothing else behind.
      await pdfs.forget();
    },
  );
  final signedIn = switch (account.state) {
    SignedIn(:final userId) => userId.value,
    _ => null,
  };
  if (signedIn == null) unawaited(setAsideUnnamedConversation(preferences));
  unawaited(nameLabelPresets(preferences, signedIn));
  final sync = SyncController(
    account: account,
    synchronizer: Synchronizer(syncStore, server),
    store: syncStore,
    edits: database.tableUpdates(
      TableUpdateQuery.onAllTables([
        database.decks,
        database.cards,
        database.reviews,
        database.cardMemories,
        database.studySettings,
        database.exams,
        database.studyTimeChoices,
        database.mediaUploads,
        database.mediaDeletions,
      ]),
    ),
    media: media,
    serverWait: serverWait,
  )..start();
  final imports = extraction == null
      ? null
      : PhotoImports(
          refiner: refiner,
          newId: uuid.v7,
          client: extraction,
          photos: const DevicePhotoSource(),
          pdfs: pdfs,
          preferences: preferences,
          store: jobStore,
          decks: deckRepository,
        );
  if (imports != null) {
    void follow(AccountState state) => unawaited(
      imports.openFor(switch (state) {
        SignedIn(:final userId) => userId,
        _ => null,
      }),
    );
    follow(account.state);
    account.stateChanges.listen(follow);
  }
  return ProviderScope(
    overrides: [
      deckRepositoryProvider.overrideWithValue(deckRepository),
      mediaStoreProvider.overrideWithValue(media),
      sharingServiceProvider.overrideWithValue(
        sharing == null
            ? null
            : SharingService(
                server: sharing,
                decks: deckRepository,
                reachability: reachability,
                clock: DateTime.now,
              ),
      ),
      photoImportProvider.overrideWithValue(
        imports == null
            ? null
            : (context, deck) =>
                  importFromPhoto(context, imports: imports, deck: deck),
      ),
      pdfImportProvider.overrideWithValue(
        imports == null
            ? null
            : (context, deck) =>
                  importFromPdf(context, imports: imports, deck: deck),
      ),
      photoImportsProvider.overrideWithValue(imports),
      studyRepositoryProvider.overrideWithValue(studyRepository),
      schedulerProvider.overrideWithValue(scheduler),
      studyClockProvider.overrideWithValue(DateTime.now),
      studyZoneProvider.overrideWithValue(localOffsetAt),
      studyStorageProvider.overrideWithValue(preferences),
      studyRandomProvider.overrideWithValue(
        (start) => Random(start.microsecondsSinceEpoch),
      ),
      accountServiceProvider.overrideWithValue(account),
      planServerProvider.overrideWithValue(
        plans ?? const UnavailablePlanServer(),
      ),
      aiConnectionsServerProvider.overrideWithValue(
        aiConnections ?? const UnavailableAiConnectionsServer(),
      ),
      aiNoteNamesProvider.overrideWith(
        (ref) => [
          for (final deck in ref.watch(decksProvider).value ?? const <Deck>[])
            deck.name,
        ],
      ),
      purchaseStoreProvider.overrideWithValue(
        purchases ?? const UnavailablePurchaseStore(),
      ),
      photoLimitOfferProvider.overrideWith(
        (ref) => ref.watch(purchaseOfferProvider),
      ),
      offeredPdfProvider.overrideWith((ref) {
        final plans = ref.watch(planServerProvider);
        return () async => (await plans.plusLimits()).pdfMegabytes;
      }),
      cardReportProvider.overrideWith(
        (ref) => ref.watch(sharingServiceProvider)?.reportMadeCard,
      ),
      cardEditingProvider.overrideWithValue(
        (context, cells) => Navigator.of(context).push(
          MaterialPageRoute<List<Cell>>(
            builder: (_) => CardEditorScreen.unsaved(
              cells: cells,
              preview: (cells) => CardPreviewScreen(cells: cells),
            ),
          ),
        ),
      ),
      appVersionProvider.overrideWithValue(version),
      accountDataProvider.overrideWithValue(switch (AccountDataWithConversation(
        sync,
        preferences,
      )) {
        final data when imports != null => AccountDataWithPhotoImport(
          data,
          imports,
        ),
        final data => data,
      }),
      syncControllerProvider.overrideWithValue(sync),
      themeStorageProvider.overrideWithValue(preferences),
      deckStorageProvider.overrideWithValue(preferences),
      labelOwnerProvider.overrideWith(
        (ref) => ref.watch(
          accountStateProvider.select(
            (account) => account is SignedIn ? account.userId.value : null,
          ),
        ),
      ),
      goalDayOwnerProvider.overrideWith(
        (ref) => ref.watch(
          accountStateProvider.select(
            (account) => account is SignedIn ? account.userId.value : null,
          ),
        ),
      ),
      assistantClientProvider.overrideWithValue(assistant),
      assistantStorageProvider.overrideWithValue(preferences),
      assistantPhotoSourceProvider.overrideWithValue(const DevicePhotoSource()),
    ],
    child: const KnownoApp(),
  );
}

/// The application root, opening on the account gate in the theme the user
/// chose, every route closing the keyboard as [KeyboardDismissal] says, and
/// under the photo import's bar while one is under way.
class KnownoApp extends ConsumerWidget {
  const KnownoApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final imports = ref.watch(photoImportsProvider);
    return MaterialApp(
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: ref.watch(themeModeProvider),
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // A screen that draws nothing of its own under the status bar keeps the
      // glyphs that read on the theme's ground.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppStatusBar.over(Theme.of(context).brightness),
        child: KeyboardDismissal(
          child: imports == null || child == null
              ? child
              : PhotoImportFrame(imports: imports, child: child),
        ),
      ),
      home: const AccountGate(signedIn: HomeScreen()),
    );
  }
}
