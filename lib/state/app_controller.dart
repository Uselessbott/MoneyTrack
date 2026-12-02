import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../models/credit.dart';
import '../models/expense.dart';
import '../models/loan.dart';
import '../services/loan_widget_service.dart';
import '../services/notification_service.dart';

class AppController extends ChangeNotifier {
  AppController({
    required this.database,
    required this.notifications,
  });

  final AppDatabase database;
  final NotificationService notifications;

  static const LoanWidgetService _loanWidget = LoanWidgetService();

  List<Expense> expenses = [];
  List<Credit> credits = [];
  List<Loan> loans = [];

  bool loading = true;

  Future<void> initialize() async {
    await reload();
  }

  Future<void> reload() async {
    loading = true;
    notifyListeners();

    expenses = await database.getExpenses();
    credits = await database.getCredits();
    loans = await database.getLoans();

    loading = false;
    notifyListeners();

    // Keep the Android home-screen widget in sync with any data change.
    await _loanWidget.refresh();
  }

  // ---------------------------------------------------------------------------
  // TOTALS & SORTING
  // ---------------------------------------------------------------------------

  double get totalSpent =>
      expenses.fold<double>(0, (sum, e) => sum + e.amount);

  double get totalCredits =>
      credits.fold<double>(0, (sum, c) => sum + c.amount);

  double get netSpent => totalSpent - totalCredits;

  double get totalLoanAmount => totalOutstanding;

  double get totalMonthlyDue => loans
      .where((loan) => !loan.isFullyPaid)
      .fold<double>(0, (sum, loan) => sum + loan.monthlyAmount);

  double get totalOutstanding => loans
      .where((loan) => !loan.paid && !loan.isLent)
      .fold<double>(0, (sum, loan) {
        for (var month = 1; month <= loan.tenureMonths; month++) {
          if (!loan.isMonthPaid(month)) sum += loan.amountForMonth(month);
        }
        return sum;
      });

  double get totalLentOutstanding => loans
      .where((loan) => !loan.paid && loan.isLent)
      .fold<double>(0, (sum, loan) {
        for (var month = 1; month <= loan.tenureMonths; month++) {
          if (!loan.isMonthPaid(month)) sum += loan.amountForMonth(month);
        }
        return sum;
      });

  List<Loan> get unpaidLoans =>
      loans.where((loan) => !loan.isFullyPaid).toList();

  /// All unpaid loans, sorted by their next unpaid installment date.
  /// Earliest first.
  List<Loan> get sortedUnpaidLoans {
    final list = loans.where((loan) => !loan.isFullyPaid).toList();
    list.sort((a, b) {
      final aNext = a.nextUnpaidMonth;
      final bNext = b.nextUnpaidMonth;
      if (aNext == null && bNext == null) return 0;
      if (aNext == null) return 1;
      if (bNext == null) return -1;
      final aDue = a.dueDateForMonth(aNext);
      final bDue = b.dueDateForMonth(bNext);
      return aDue.compareTo(bDue);
    });
    return list;
  }

  // ---------------------------------------------------------------------------
  // EXPENSES
  // ---------------------------------------------------------------------------

  Future<void> addExpense({
    required double amount,
    required String title,
    required DateTime date,
    required String note,
    String category = '',
  }) async {
    await database.insertExpense(
      amount: amount,
      title: title,
      date: date,
      note: note,
      category: category,
    );
    await reload();
  }

  Future<void> updateExpense({
    required Expense expense,
    required double amount,
    required String title,
    required DateTime date,
    required String note,
    String category = '',
  }) async {
    await database.updateExpense(
      id: expense.id,
      amount: amount,
      title: title,
      date: date,
      note: note,
      category: category,
    );
    await reload();
  }

  Future<void> deleteExpense(Expense expense) async {
    await database.deleteExpense(expense.id);
    await reload();
  }

  // ---------------------------------------------------------------------------
  // CREDITS
  // ---------------------------------------------------------------------------

  Future<void> addCredit({
    required double amount,
    required String title,
    required DateTime date,
    required String note,
  }) async {
    await database.insertCredit(
      amount: amount,
      title: title,
      date: date,
      note: note,
    );
    await reload();
  }

  Future<void> updateCredit({
    required Credit credit,
    required double amount,
    required String title,
    required DateTime date,
    required String note,
  }) async {
    await database.updateCredit(
      id: credit.id,
      amount: amount,
      title: title,
      date: date,
      note: note,
    );
    await reload();
  }

  Future<void> deleteCredit(Credit credit) async {
    await database.deleteCredit(credit.id);
    await reload();
  }

  // ---------------------------------------------------------------------------
  // LOANS
  // ---------------------------------------------------------------------------

  Future<void> addLoan({
    required String title,
    required double amount,
    required DateTime startDate,
    required DateTime dueDate,
    required int tenureMonths,
    required double monthlyAmount,
    required String note,
    String paymentMode = 'fixed',
    List<double> customMonthlyAmounts = const [],
    String direction = 'borrowed',
  }) async {
    final id = await database.insertLoan(
      title: title,
      amount: amount,
      startDate: startDate,
      dueDate: dueDate,
      tenureMonths: tenureMonths,
      monthlyAmount: monthlyAmount,
      note: note,
      paymentMode: paymentMode,
      customMonthlyAmounts: customMonthlyAmounts,
      direction: direction,
    );

    await reload();

    final loan = loans.firstWhere((item) => item.id == id);
    // Schedule reminders ONCE, here.
    await _safe(() => notifications.scheduleLoan(loan));
  }

  Future<void> updateLoan({
    required Loan loan,
    required String title,
    required double amount,
    required DateTime startDate,
    required DateTime dueDate,
    required int tenureMonths,
    required double monthlyAmount,
    required String note,
    String paymentMode = 'fixed',
    List<double> customMonthlyAmounts = const [],
    String direction = 'borrowed',
  }) async {
    // Cancel existing, then reschedule. Only place we ever do this.
    await _safe(
          () => notifications.cancelLoan(
        loan.id,
        tenure: loan.tenureMonths,
      ),
    );

    final keptPaidMonths =
    loan.paidMonths.where((m) => m >= 1 && m <= tenureMonths).toList()
      ..sort();

    await database.updateLoan(
      id: loan.id,
      title: title,
      amount: amount,
      startDate: startDate,
      dueDate: dueDate,
      tenureMonths: tenureMonths,
      monthlyAmount: monthlyAmount,
      note: note,
      paymentMode: paymentMode,
      customMonthlyAmounts: customMonthlyAmounts,
      direction: direction,
      paidMonths: keptPaidMonths,
    );

    await reload();

    final updated = loans.firstWhere((item) => item.id == loan.id);
    await _safe(() => notifications.scheduleLoan(updated));
  }

  Future<void> toggleLoanMonthPaid(Loan loan, int month) async {
    final currentlyPaid = loan.isMonthPaid(month);

    // Just toggle the month. No auto-expense creation.
    await database.setLoanMonthPaid(loan.id, month, !currentlyPaid);

    await reload();

    final updated = loans.firstWhere((item) => item.id == loan.id);
    if (currentlyPaid) {
      // Was paid, now unpaid: schedule this month's reminders.
      await _safe(() => notifications.scheduleMonth(updated, month));
    } else {
      // Was unpaid, now paid: cancel this month's reminders.
      await _safe(() => notifications.cancelMonth(loan.id, month));
    }
  }

  Future<void> markAllLoanMonthsPaid(Loan loan, bool paid) async {
    if (paid) {
      final allMonths = List<int>.generate(loan.tenureMonths, (i) => i + 1);
      await database.setLoanPaidMonths(loan.id, allMonths);
      await _safe(
        () => notifications.cancelLoan(loan.id, tenure: loan.tenureMonths),
      );
      await reload();
    } else {
      await database.setLoanPaidMonths(loan.id, []);
      await reload();
      final updated = loans.firstWhere((item) => item.id == loan.id);
      await _safe(() => notifications.scheduleLoan(updated));
    }
  }

  Future<void> toggleLoanPaid(Loan loan) async {
    final newPaid = !loan.paid;

    if (newPaid) {
      // Archiving: cancel everything.
      await _safe(
        () => notifications.cancelLoan(loan.id, tenure: loan.tenureMonths),
      );
    }

    await database.setLoanPaid(loan.id, newPaid);
    await reload();

    if (!newPaid) {
      // Unarchiving: reschedule.
      final updated = loans.firstWhere((item) => item.id == loan.id);
      await _safe(() => notifications.scheduleLoan(updated));
    }
  }

  Future<void> deleteLoan(Loan loan) async {
    // Cancel notifications and delete the loan.
    await _safe(
          () => notifications.cancelLoan(
        loan.id,
        tenure: loan.tenureMonths,
      ),
    );

    await database.deleteLoan(loan.id);
    await reload();
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  Future<void> _safe(Future<void> Function() action) async {
    try {
      await action();
    } catch (e, st) {
      debugPrint('[controller] notification error: $e\n$st');
    }
  }
}
