import { unparse } from 'papaparse';
import { TimeEntry } from '../../types/timeEntry';
import { Project } from '../../types/project';
import { format } from 'date-fns';

interface CSVRow {
  Date: string;
  Project: string;
  Task: string;
  'Start Time': string;
  'End Time': string;
  'Duration (hours)': string;
  Type: string;
  Description: string;
}

export function exportToCSV(
  entries: TimeEntry[],
  projects: Project[],
  filename: string = 'work-hours-export.csv'
): void {
  // Create a map for quick project lookup
  const projectMap = new Map(projects.map((p) => [p.id, p]));

  // Convert entries to CSV rows
  const csvData: CSVRow[] = entries.map((entry) => {
    const project = entry.projectId ? projectMap.get(entry.projectId) : null;
    const task = project?.tasks.find((t) => t.id === entry.taskId);

    return {
      Date: entry.date,
      Project: project?.name || 'Unassigned',
      Task: task?.name || '-',
      'Start Time': entry.startTime ? format(new Date(entry.startTime), 'HH:mm') : '-',
      'End Time': entry.endTime ? format(new Date(entry.endTime), 'HH:mm') : '-',
      'Duration (hours)': (entry.duration / 60).toFixed(2),
      Type: entry.type,
      Description: entry.description,
    };
  });

  // Convert to CSV string
  const csv = unparse(csvData);

  // Create download link
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
  const link = document.createElement('a');
  const url = URL.createObjectURL(blob);

  link.setAttribute('href', url);
  link.setAttribute('download', filename);
  link.style.visibility = 'hidden';
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
}
