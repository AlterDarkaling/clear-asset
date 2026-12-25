import 'package:clear_asset/core/utils/date_key.dart';
import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/account_repository.dart';
import 'package:clear_asset/data/repositories/backup_repository.dart';
import 'package:clear_asset/data/repositories/pay_cycle_repository.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/data/repositories/snapshot_repository.dart';
import 'package:clear_asset/domain/models/asset_category.dart';
import 'package:clear_asset/domain/models/valuation_models.dart';
import 'package:clear_asset/domain/services/valuation_engine.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pairs an active [AccountRow] with its carried-forward balance in integer
/// cents on the current evaluation date.
final class AccountWithBalance {
  const AccountWithBalance({
    required this.account,
    required this.balanceCents,
  });

  final AccountRow account;
  final int balanceCents;

  AssetCategory get category => AssetCategory.fromStorage(account.category);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AccountWithBalance &&
        other.account == account &&
        other.balanceCents == balanceCents;
  }

  @override
  int get hashCode => Object.hash(account, balanceCents);
}

/// Manages privacy masking (`••••••`) across the application.
class AmountMaskedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() {
    state = !state;
  }

  void setMasked(bool masked) {
    state = masked;
  }
}

/// Root SQLite database provider. Overridden with an in-memory DB in tests.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.defaults();
  ref.onDispose(db.close);
  return db;
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(databaseProvider));
});

final snapshotRepositoryProvider = Provider<SnapshotRepository>((ref) {
  return SnapshotRepository(ref.watch(databaseProvider));
});

final payCycleRepositoryProvider = Provider<PayCycleRepository>((ref) {
  return PayCycleRepository(ref.watch(databaseProvider));
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(databaseProvider));
});

final valuationEngineProvider = Provider<ValuationEngine>((ref) {
  return const ValuationEngine();
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepository(
    ref.watch(databaseProvider),
    valuationEngine: ref.watch(valuationEngineProvider),
  );
});

/// Current local calendar `YYYY-MM-DD` date key. Overridable in tests.
final todayKeyProvider = Provider<String>((ref) {
  return DateKey.today();
});

/// Returns a [DateTime] whose local calendar day matches [todayKey], preserving
/// the current wall-clock time-of-day for ordered audit timestamps.
DateTime effectiveNowForDateKey(String todayKey) {
  final realNow = DateTime.now();
  if (todayKey == DateKey.today(now: realNow)) {
    return realNow;
  }
  final todayDt = DateKey.parse(todayKey);
  return DateTime(
    todayDt.year,
    todayDt.month,
    todayDt.day,
    realNow.hour,
    realNow.minute,
    realNow.second,
  );
}

final amountMaskedProvider = NotifierProvider<AmountMaskedNotifier, bool>(
  AmountMaskedNotifier.new,
);

final activeAccountsProvider = StreamProvider<List<AccountRow>>((ref) {
  return ref.watch(accountRepositoryProvider).watchActiveAccounts();
});

final allAccountsProvider = StreamProvider<List<AccountRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.accounts)
        ..orderBy([
          (t) => OrderingTerm.asc(t.sortOrder),
          (t) => OrderingTerm.asc(t.createdAt),
        ]))
      .watch();
});

final allSnapshotsProvider = StreamProvider<List<BalanceSnapshotRow>>((ref) {
  return ref.watch(snapshotRepositoryProvider).watchAllSnapshots();
});

final accountEditLogsProvider =
    StreamProvider.autoDispose.family<List<BalanceEditLogRow>, String>(
  (ref, accountId) {
    return ref.watch(snapshotRepositoryProvider).watchEditLogs(accountId);
  },
);

AsyncValue<R> _combineAsync2<A, B, R>(
  AsyncValue<A> first,
  AsyncValue<B> second,
  R Function(A a, B b) combine,
) {
  if (first.hasError) {
    return AsyncValue.error(first.error!, first.stackTrace!);
  }
  if (second.hasError) {
    return AsyncValue.error(second.error!, second.stackTrace!);
  }
  final firstVal = first.value;
  final secondVal = second.value;
  if (firstVal == null || secondVal == null) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(combine(firstVal, secondVal));
}

/// Active accounts paired with their carried-forward balances on [todayKeyProvider].
final activeAccountsWithBalancesProvider =
    Provider<AsyncValue<List<AccountWithBalance>>>((ref) {
  final accountsAsync = ref.watch(activeAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final engine = ref.watch(valuationEngineProvider);
  final todayKey = ref.watch(todayKeyProvider);

  return _combineAsync2(accountsAsync, snapshotsAsync, (accounts, snapshots) {
    final index = engine.buildIndex(snapshots);
    return [
      for (final account in accounts)
        AccountWithBalance(
          account: account,
          balanceCents: index.effectiveBalanceOn(account.id, todayKey),
        ),
    ];
  });
});

/// Portfolio valuation on [todayKeyProvider] evaluated across ALL accounts
/// (including archived accounts) so historical/archive invariants stay intact.
final currentPortfolioValuationProvider =
    Provider<AsyncValue<PortfolioValuation>>((ref) {
  final allAccountsAsync = ref.watch(allAccountsProvider);
  final snapshotsAsync = ref.watch(allSnapshotsProvider);
  final engine = ref.watch(valuationEngineProvider);
  final todayKey = ref.watch(todayKeyProvider);

  return _combineAsync2(
    allAccountsAsync,
    snapshotsAsync,
    (allAccounts, snapshots) =>
        engine.evaluateOn(todayKey, allAccounts, snapshots),
  );
});
