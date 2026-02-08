export interface FederalHoliday {
  id: string;
  name: string;
  date: string;         // YYYY-MM-DD
  year: number;
  isObserved: boolean;  // Did user work this day?
  autoCreated: boolean; // Auto-created 8hr entry?
}
