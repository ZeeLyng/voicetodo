import { useState, useEffect } from 'react';
import { useFederalHolidays } from './hooks/useFederalHolidays';
import { useTimeEntries } from './hooks/useTimeEntries';
import { useProjects } from './hooks/useProjects';
import { useExport } from './hooks/useExport';
import Timer from './components/Timer/Timer';
import { generateReport } from './services/calculations/reportAggregations';
import { formatDuration, getCurrentMonthRange } from './utils/dateHelpers';

type Tab = 'timer' | 'entries' | 'projects' | 'reports';

function ProductionApp() {
  const [activeTab, setActiveTab] = useState<Tab>('timer');
  const [dateRange, setDateRange] = useState(getCurrentMonthRange());

  const holidays = useFederalHolidays();
  const timeEntries = useTimeEntries();
  const projects = useProjects();
  const { exportCSV, exportPDF } = useExport();

  // Filter entries by date range
  const filteredEntries = timeEntries.getEntriesInRange(dateRange.start, dateRange.end);

  // Generate report
  const report = generateReport(filteredEntries, projects.projects, holidays.holidays);

  // Initialize on mount
  useEffect(() => {
    // Hooks auto-initialize, nothing needed here
  }, []);

  const handleExportCSV = () => {
    exportCSV(filteredEntries, projects.projects, dateRange);
  };

  const handleExportPDF = () => {
    exportPDF(filteredEntries, projects.projects, report, dateRange);
  };

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white shadow-sm border-b">
        <div className="max-w-7xl mx-auto px-4 py-4 sm:px-6 lg:px-8">
          <div className="flex justify-between items-center">
            <h1 className="text-3xl font-bold text-gray-900">Work Hours Tracker</h1>
            <div className="flex gap-2">
              <button
                onClick={handleExportCSV}
                className="bg-green-600 hover:bg-green-700 text-white px-4 py-2 rounded-lg text-sm font-medium transition-colors"
              >
                Export CSV
              </button>
              <button
                onClick={handleExportPDF}
                className="bg-red-600 hover:bg-red-700 text-white px-4 py-2 rounded-lg text-sm font-medium transition-colors"
              >
                Export PDF
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* Navigation Tabs */}
      <nav className="bg-white border-b">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex space-x-8">
            {[
              { id: 'timer', label: 'Timer', icon: '⏱️' },
              { id: 'entries', label: 'Entries', icon: '📝' },
              { id: 'projects', label: 'Projects', icon: '📁' },
              { id: 'reports', label: 'Reports', icon: '📊' },
            ].map((tab) => (
              <button
                key={tab.id}
                onClick={() => setActiveTab(tab.id as Tab)}
                className={`py-4 px-1 border-b-2 font-medium text-sm transition-colors ${
                  activeTab === tab.id
                    ? 'border-blue-500 text-blue-600'
                    : 'border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300'
                }`}
              >
                <span className="mr-2">{tab.icon}</span>
                {tab.label}
              </button>
            ))}
          </div>
        </div>
      </nav>

      {/* Main Content */}
      <main className="max-w-7xl mx-auto px-4 py-8 sm:px-6 lg:px-8">
        {/* Loading States */}
        {(timeEntries.loading || projects.loading || holidays.loading) && (
          <div className="bg-blue-50 border-l-4 border-blue-500 p-4 mb-6">
            <p className="text-blue-800">Loading data...</p>
          </div>
        )}

        {/* Error States */}
        {(timeEntries.error || projects.error || holidays.error) && (
          <div className="bg-red-50 border-l-4 border-red-500 p-4 mb-6">
            <p className="text-red-800">
              {timeEntries.error || projects.error || holidays.error}
            </p>
          </div>
        )}

        {/* Tab Content */}
        {activeTab === 'timer' && (
          <div className="max-w-2xl mx-auto">
            <Timer />
          </div>
        )}

        {activeTab === 'entries' && (
          <div className="bg-white rounded-lg shadow p-6">
            <h2 className="text-2xl font-bold mb-6">Time Entries</h2>

            {/* Date Filter */}
            <div className="mb-6 flex gap-4 items-end">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-2">
                  Start Date
                </label>
                <input
                  type="date"
                  value={dateRange.start}
                  onChange={(e) => setDateRange({ ...dateRange, start: e.target.value })}
                  className="border border-gray-300 rounded-lg px-4 py-2"
                />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-2">
                  End Date
                </label>
                <input
                  type="date"
                  value={dateRange.end}
                  onChange={(e) => setDateRange({ ...dateRange, end: e.target.value })}
                  className="border border-gray-300 rounded-lg px-4 py-2"
                />
              </div>
              <button
                onClick={() => setDateRange(getCurrentMonthRange())}
                className="bg-gray-600 hover:bg-gray-700 text-white px-4 py-2 rounded-lg"
              >
                This Month
              </button>
            </div>

            {/* Entries List */}
            <div className="space-y-3">
              {filteredEntries.length === 0 ? (
                <p className="text-gray-500 text-center py-8">
                  No entries found for this date range
                </p>
              ) : (
                filteredEntries.map((entry) => {
                  const project = projects.getProjectById(entry.projectId || '');
                  return (
                    <div
                      key={entry.id}
                      className={`border rounded-lg p-4 ${
                        entry.type === 'holiday'
                          ? 'bg-green-50 border-green-300'
                          : 'bg-white border-gray-200'
                      }`}
                    >
                      <div className="flex justify-between items-start">
                        <div>
                          <p className="font-semibold text-gray-900">{entry.description}</p>
                          <p className="text-sm text-gray-600 mt-1">
                            {entry.date} • {entry.type}
                            {project && ` • ${project.name}`}
                          </p>
                        </div>
                        <div className="text-right">
                          <p className="font-bold text-gray-900">
                            {formatDuration(entry.duration)}
                          </p>
                        </div>
                      </div>
                    </div>
                  );
                })
              )}
            </div>
          </div>
        )}

        {activeTab === 'projects' && (
          <div className="bg-white rounded-lg shadow p-6">
            <h2 className="text-2xl font-bold mb-6">Projects</h2>

            <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
              {projects.getActiveProjects().map((project) => (
                <div key={project.id} className="border rounded-lg p-4">
                  <div className="flex items-center gap-2 mb-2">
                    <div
                      className="w-4 h-4 rounded"
                      style={{ backgroundColor: project.color }}
                    />
                    <h3 className="font-semibold text-gray-900">{project.name}</h3>
                  </div>
                  <p className="text-sm text-gray-600">{project.tasks.length} tasks</p>
                  <div className="mt-2">
                    {project.tasks.filter((t) => t.isActive).map((task) => (
                      <div key={task.id} className="text-sm text-gray-600 ml-4">
                        • {task.name}
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>

            {projects.getActiveProjects().length === 0 && (
              <p className="text-gray-500 text-center py-8">
                No projects yet. Use the demo page to create sample projects.
              </p>
            )}
          </div>
        )}

        {activeTab === 'reports' && (
          <div className="space-y-6">
            {/* Summary Cards */}
            <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
              <div className="bg-white rounded-lg shadow p-6">
                <h3 className="text-sm font-medium text-gray-600 mb-2">Total Hours</h3>
                <p className="text-3xl font-bold text-gray-900">
                  {report.totalHours.toFixed(1)}h
                </p>
              </div>
              <div className="bg-white rounded-lg shadow p-6">
                <h3 className="text-sm font-medium text-gray-600 mb-2">Billable Hours</h3>
                <p className="text-3xl font-bold text-blue-600">
                  {report.billableHours.toFixed(1)}h
                </p>
              </div>
              <div className="bg-white rounded-lg shadow p-6">
                <h3 className="text-sm font-medium text-gray-600 mb-2">Holiday Hours</h3>
                <p className="text-3xl font-bold text-green-600">
                  {report.holidayHours.toFixed(1)}h
                </p>
              </div>
            </div>

            {/* Project Breakdown */}
            <div className="bg-white rounded-lg shadow p-6">
              <h3 className="text-xl font-bold mb-4">Project Breakdown</h3>
              {report.projectBreakdown.length === 0 ? (
                <p className="text-gray-500 text-center py-8">No project data available</p>
              ) : (
                <div className="space-y-3">
                  {report.projectBreakdown.map((pb) => (
                    <div key={pb.projectId} className="flex items-center gap-4">
                      <div
                        className="w-4 h-4 rounded"
                        style={{ backgroundColor: pb.projectColor }}
                      />
                      <div className="flex-1">
                        <p className="font-medium text-gray-900">{pb.projectName}</p>
                        <div className="w-full bg-gray-200 rounded-full h-2 mt-1">
                          <div
                            className="h-2 rounded-full"
                            style={{
                              width: `${pb.percentage}%`,
                              backgroundColor: pb.projectColor,
                            }}
                          />
                        </div>
                      </div>
                      <div className="text-right">
                        <p className="font-bold text-gray-900">{pb.hours.toFixed(1)}h</p>
                        <p className="text-sm text-gray-600">{pb.percentage.toFixed(1)}%</p>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>

            {/* Daily Breakdown */}
            <div className="bg-white rounded-lg shadow p-6">
              <h3 className="text-xl font-bold mb-4">Daily Breakdown</h3>
              {report.dailyBreakdown.length === 0 ? (
                <p className="text-gray-500 text-center py-8">No daily data available</p>
              ) : (
                <div className="space-y-2">
                  {report.dailyBreakdown.map((db) => (
                    <div
                      key={db.date}
                      className={`flex justify-between items-center p-3 rounded ${
                        db.isHoliday ? 'bg-green-50' : 'bg-gray-50'
                      }`}
                    >
                      <div>
                        <p className="font-medium text-gray-900">
                          {db.date}
                          {db.isHoliday && (
                            <span className="ml-2 text-xs bg-green-200 text-green-800 px-2 py-1 rounded">
                              Holiday
                            </span>
                          )}
                        </p>
                        <p className="text-sm text-gray-600">{db.entries} entries</p>
                      </div>
                      <p className="font-bold text-gray-900">{db.hours.toFixed(1)}h</p>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}
      </main>
    </div>
  );
}

export default ProductionApp;
