// UTC midnight encodes a calendar date, never an instant to convert to local time.
DateTime calendarDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);
