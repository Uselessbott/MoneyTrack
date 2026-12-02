package com.money.moneytrack

import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import java.io.File
import java.text.NumberFormat
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Locale

/** Shared DB reader and formatters for the widget provider and its list adapter. */
object LoanWidgetData {
    private const val DB_NAME = "money_tracker.db"

    private val dateFormatter = DateTimeFormatter.ofPattern("dd MMM", Locale.getDefault())

    data class LoanItem(
        val title: String,
        val amount: Double,
        val dueDate: LocalDate,
        val isLent: Boolean,
        val isOverdue: Boolean,
    )

    fun color(context: Context, resId: Int): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            context.getColor(resId)
        } else {
            @Suppress("DEPRECATION")
            context.resources.getColor(resId)
        }

    fun currency(value: Double): String =
        NumberFormat.getCurrencyInstance(Locale("en", "IN"))
            .format(value)
            .replace('\u00A0', ' ')

    fun dueLabel(context: Context, dueDate: LocalDate): String {
        val days = ChronoUnit.DAYS.between(LocalDate.now(), dueDate)
        return when {
            days < 0 -> {
                val count = (-days).toInt()
                context.resources.getQuantityString(R.plurals.widget_overdue_by, count, count)
            }
            days == 0L -> context.getString(R.string.widget_due_today)
            else -> {
                val count = days.toInt()
                context.resources.getQuantityString(R.plurals.widget_due_in, count, count)
            }
        }
    }

    fun subtitle(context: Context, item: LoanItem): String =
        "${currency(item.amount)} · ${dateFormatter.format(item.dueDate)} · ${dueLabel(context, item.dueDate)}"

    /** Mirrors Dart's addMonths: clamp to the last day of the target month. */
    private fun addMonths(date: LocalDate, months: Long): LocalDate {
        val target = date.plusMonths(months)
        return target.withDayOfMonth(minOf(date.dayOfMonth, target.lengthOfMonth()))
    }

    /** Dates are stored by Dart as ISO-8601 strings; the date part is enough. */
    private fun parseDate(value: String?): LocalDate? = try {
        if (value.isNullOrEmpty()) null else LocalDate.parse(value.take(10))
    } catch (e: Exception) {
        null
    }

    /**
     * Active loans/lends with their next unpaid installment date, sorted by
     * nearest due first. Archived and fully paid loans are excluded.
     */
    fun readItems(context: Context): List<LoanItem> {
        val path = context.getDatabasePath(DB_NAME)?.path ?: return emptyList()
        if (!File(path).exists()) return emptyList()

        var db: SQLiteDatabase? = null
        var cursor: Cursor? = null
        try {
            db = SQLiteDatabase.openDatabase(path, null, SQLiteDatabase.OPEN_READONLY)
            cursor = db.rawQuery(
                "SELECT title, start_date, tenure_months, monthly_amount, " +
                    "payment_mode, custom_monthly_amounts, paid_months, paid, direction " +
                    "FROM loans",
                null,
            )

            val titleIndex = cursor.getColumnIndexOrThrow("title")
            val startIndex = cursor.getColumnIndexOrThrow("start_date")
            val tenureIndex = cursor.getColumnIndexOrThrow("tenure_months")
            val monthlyIndex = cursor.getColumnIndexOrThrow("monthly_amount")
            val modeIndex = cursor.getColumnIndexOrThrow("payment_mode")
            val customIndex = cursor.getColumnIndexOrThrow("custom_monthly_amounts")
            val paidMonthsIndex = cursor.getColumnIndexOrThrow("paid_months")
            val paidIndex = cursor.getColumnIndexOrThrow("paid")
            val directionIndex = cursor.getColumnIndexOrThrow("direction")

            val today = LocalDate.now()
            val result = mutableListOf<LoanItem>()

            while (cursor.moveToNext()) {
                if (cursor.getInt(paidIndex) == 1) continue // archived

                val tenure = cursor.getInt(tenureIndex).coerceAtLeast(0)
                val paidMonths = cursor.getString(paidMonthsIndex)
                    ?.split(',')
                    ?.mapNotNull { it.trim().toIntOrNull() }
                    ?.toSet()
                    ?: emptySet()

                var nextMonth: Int? = null
                for (month in 1..tenure) {
                    if (month !in paidMonths) {
                        nextMonth = month
                        break
                    }
                }
                val month = nextMonth ?: continue // fully paid -> no due date

                val startDate = parseDate(cursor.getString(startIndex)) ?: continue
                val dueDate = addMonths(startDate, (month - 1).toLong())

                val monthly = cursor.getDouble(monthlyIndex)
                val isCustom = cursor.getString(modeIndex) == "custom"
                val customAmounts = cursor.getString(customIndex)
                    ?.split(',')
                    ?.mapNotNull { it.trim().toDoubleOrNull() }
                    ?: emptyList()
                val amount = if (isCustom && customAmounts.size >= month) {
                    customAmounts[month - 1]
                } else {
                    monthly
                }

                result.add(
                    LoanItem(
                        title = cursor.getString(titleIndex) ?: "Loan",
                        amount = amount,
                        dueDate = dueDate,
                        isLent = cursor.getString(directionIndex) == "lent",
                        isOverdue = dueDate.isBefore(today),
                    ),
                )
            }

            return result.sortedWith(compareBy<LoanItem> { it.dueDate }.thenBy { it.title })
        } catch (e: Exception) {
            return emptyList()
        } finally {
            cursor?.close()
            db?.close()
        }
    }
}
