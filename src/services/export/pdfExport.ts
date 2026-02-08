import jsPDF from 'jspdf';
import autoTable from 'jspdf-autotable';
import { TimeEntry } from '../../types/timeEntry';
import { Project } from '../../types/project';
import { ReportData } from '../../types/report';
import { format } from 'date-fns';

export function exportToPDF(
  entries: TimeEntry[],
  projects: Project[],
  reportData: ReportData,
  filename: string = 'work-hours-report.pdf'
): void {
  const doc = new jsPDF();

  // Create project map for lookup
  const projectMap = new Map(projects.map((p) => [p.id, p]));

  // Header
  doc.setFontSize(20);
  doc.text('Work Hours Report', 14, 20);

  doc.setFontSize(10);
  doc.text(`Generated: ${format(new Date(), 'MMM dd, yyyy HH:mm')}`, 14, 28);

  // Summary section
  doc.setFontSize(14);
  doc.text('Summary', 14, 40);

  doc.setFontSize(10);
  let yPos = 48;

  const summaryData = [
    ['Total Hours:', `${reportData.totalHours.toFixed(2)} hours`],
    ['Billable Hours:', `${reportData.billableHours.toFixed(2)} hours`],
    ['Holiday Hours:', `${reportData.holidayHours.toFixed(2)} hours`],
    ['Total Entries:', `${entries.length}`],
  ];

  summaryData.forEach(([label, value]) => {
    doc.text(label, 14, yPos);
    doc.text(value, 80, yPos);
    yPos += 6;
  });

  // Project breakdown
  if (reportData.projectBreakdown.length > 0) {
    yPos += 8;
    doc.setFontSize(14);
    doc.text('Project Breakdown', 14, yPos);
    yPos += 8;

    const projectTableData = reportData.projectBreakdown.map((pb) => [
      pb.projectName,
      `${pb.hours.toFixed(2)} hrs`,
      `${pb.percentage.toFixed(1)}%`,
    ]);

    autoTable(doc, {
      startY: yPos,
      head: [['Project', 'Hours', 'Percentage']],
      body: projectTableData,
      theme: 'grid',
      headStyles: { fillColor: [59, 130, 246] },
    });

    yPos = (doc as any).lastAutoTable.finalY + 10;
  }

  // Time entries table
  doc.setFontSize(14);
  doc.text('Time Entries', 14, yPos);
  yPos += 8;

  const entriesTableData = entries.map((entry) => {
    const project = entry.projectId ? projectMap.get(entry.projectId) : null;
    const task = project?.tasks.find((t) => t.id === entry.taskId);

    return [
      entry.date,
      project?.name || 'Unassigned',
      task?.name || '-',
      entry.startTime ? format(new Date(entry.startTime), 'HH:mm') : '-',
      entry.endTime ? format(new Date(entry.endTime), 'HH:mm') : '-',
      (entry.duration / 60).toFixed(1),
      entry.type,
    ];
  });

  autoTable(doc, {
    startY: yPos,
    head: [['Date', 'Project', 'Task', 'Start', 'End', 'Hours', 'Type']],
    body: entriesTableData,
    theme: 'striped',
    headStyles: { fillColor: [59, 130, 246] },
    styles: { fontSize: 8 },
    columnStyles: {
      0: { cellWidth: 25 },
      1: { cellWidth: 30 },
      2: { cellWidth: 25 },
      3: { cellWidth: 18 },
      4: { cellWidth: 18 },
      5: { cellWidth: 18 },
      6: { cellWidth: 20 },
    },
  });

  // Footer
  const pageCount = doc.getNumberOfPages();
  for (let i = 1; i <= pageCount; i++) {
    doc.setPage(i);
    doc.setFontSize(8);
    doc.text(
      `Page ${i} of ${pageCount}`,
      doc.internal.pageSize.getWidth() / 2,
      doc.internal.pageSize.getHeight() - 10,
      { align: 'center' }
    );
  }

  // Save the PDF
  doc.save(filename);
}
