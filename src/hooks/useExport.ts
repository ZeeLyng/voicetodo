import { useCallback } from 'react';
import { TimeEntry } from '../types/timeEntry';
import { Project } from '../types/project';
import { ReportData } from '../types/report';
import { exportToCSV } from '../services/export/csvExport';
import { exportToPDF } from '../services/export/pdfExport';
import { format } from 'date-fns';

export function useExport() {
  const exportCSV = useCallback(
    (entries: TimeEntry[], projects: Project[], dateRange?: { start: string; end: string }) => {
      const filename = dateRange
        ? `work-hours-${dateRange.start}-to-${dateRange.end}.csv`
        : `work-hours-${format(new Date(), 'yyyy-MM-dd')}.csv`;

      exportToCSV(entries, projects, filename);
    },
    []
  );

  const exportPDF = useCallback(
    (
      entries: TimeEntry[],
      projects: Project[],
      reportData: ReportData,
      dateRange?: { start: string; end: string }
    ) => {
      const filename = dateRange
        ? `work-hours-report-${dateRange.start}-to-${dateRange.end}.pdf`
        : `work-hours-report-${format(new Date(), 'yyyy-MM-dd')}.pdf`;

      exportToPDF(entries, projects, reportData, filename);
    },
    []
  );

  return {
    exportCSV,
    exportPDF,
  };
}
