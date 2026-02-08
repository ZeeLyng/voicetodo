import { TimeEntry } from '../types/timeEntry';

/**
 * Validate that end time is after start time
 */
export function validateTimeRange(startTime: Date, endTime: Date): {
  valid: boolean;
  error?: string;
} {
  if (endTime <= startTime) {
    return {
      valid: false,
      error: 'End time must be after start time',
    };
  }

  return { valid: true };
}

/**
 * Validate that duration is reasonable (not more than 24 hours)
 */
export function validateDuration(minutes: number): {
  valid: boolean;
  error?: string;
} {
  if (minutes <= 0) {
    return {
      valid: false,
      error: 'Duration must be greater than 0',
    };
  }

  if (minutes > 24 * 60) {
    return {
      valid: false,
      error: 'Duration cannot exceed 24 hours',
    };
  }

  return { valid: true };
}

/**
 * Validate that a date is not in the future
 */
export function validateNotFutureDate(date: Date): {
  valid: boolean;
  error?: string;
} {
  const now = new Date();
  now.setHours(23, 59, 59, 999); // End of today

  if (date > now) {
    return {
      valid: false,
      error: 'Date cannot be in the future',
    };
  }

  return { valid: true };
}

/**
 * Validate a time entry
 */
export function validateTimeEntry(entry: Partial<TimeEntry>): {
  valid: boolean;
  errors: string[];
} {
  const errors: string[] = [];

  // Validate required fields
  if (!entry.startTime) {
    errors.push('Start time is required');
  }

  if (entry.type !== 'holiday' && !entry.endTime) {
    errors.push('End time is required');
  }

  // Validate time range
  if (entry.startTime && entry.endTime) {
    const timeRangeValidation = validateTimeRange(
      new Date(entry.startTime),
      new Date(entry.endTime)
    );
    if (!timeRangeValidation.valid) {
      errors.push(timeRangeValidation.error!);
    }
  }

  // Validate duration
  if (entry.duration !== undefined) {
    const durationValidation = validateDuration(entry.duration);
    if (!durationValidation.valid) {
      errors.push(durationValidation.error!);
    }
  }

  // Validate date is not in future (optional, based on settings)
  if (entry.date) {
    const dateValidation = validateNotFutureDate(new Date(entry.date));
    if (!dateValidation.valid) {
      errors.push(dateValidation.error!);
    }
  }

  return {
    valid: errors.length === 0,
    errors,
  };
}

/**
 * Validate project name
 */
export function validateProjectName(name: string): {
  valid: boolean;
  error?: string;
} {
  if (!name || name.trim().length === 0) {
    return {
      valid: false,
      error: 'Project name cannot be empty',
    };
  }

  if (name.length > 100) {
    return {
      valid: false,
      error: 'Project name must be less than 100 characters',
    };
  }

  return { valid: true };
}

/**
 * Validate hex color code
 */
export function validateHexColor(color: string): {
  valid: boolean;
  error?: string;
} {
  const hexRegex = /^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/;

  if (!hexRegex.test(color)) {
    return {
      valid: false,
      error: 'Invalid hex color format (e.g., #FF0000)',
    };
  }

  return { valid: true };
}
