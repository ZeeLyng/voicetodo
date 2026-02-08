import { useState, useEffect } from 'react';
import { calculateFederalHolidays, getCurrentYearHolidays } from './services/holidays/federalHolidays';
import { FederalHoliday } from './types/holiday';
import { TimeEntry } from './types/timeEntry';
import { Project } from './types/project';
import * as db from './services/storage/indexedDB';
import { generateId, formatDateToString } from './utils/dateHelpers';
import { generateReport } from './services/calculations/reportAggregations';

function Demo() {
  const [holidays, setHolidays] = useState<FederalHoliday[]>([]);
  const [timeEntries, setTimeEntries] = useState<TimeEntry[]>([]);
  const [projects, setProjects] = useState<Project[]>([]);
  const [message, setMessage] = useState('');
  const [year, setYear] = useState(2024);

  useEffect(() => {
    initDemo();
  }, []);

  const initDemo = async () => {
    setMessage('Initializing IndexedDB...');
    await db.initDatabase();
    setMessage('Database initialized! Ready for testing.');

    // Load existing data
    await loadData();
  };

  const loadData = async () => {
    const entries = await db.getAllTimeEntries();
    const projs = await db.getAllProjects();
    const hols = await db.getAllHolidays();

    setTimeEntries(entries.filter(e => !e.isDeleted));
    setProjects(projs);
    setHolidays(hols);
  };

  // Test 1: Calculate and display holidays
  const calculateHolidays = () => {
    const calculatedHolidays = calculateFederalHolidays(year);
    setHolidays(calculatedHolidays);
    setMessage(`✅ Calculated ${calculatedHolidays.length} federal holidays for ${year}`);
  };

  // Test 2: Save holidays to database
  const saveHolidaysToDb = async () => {
    try {
      for (const holiday of holidays) {
        await db.addHoliday(holiday);
      }
      setMessage(`✅ Saved ${holidays.length} holidays to IndexedDB`);
      await loadData();
    } catch (error) {
      setMessage(`❌ Error: ${error}`);
    }
  };

  // Test 3: Auto-create 8-hour holiday entries
  const autoCreateHolidayEntries = async () => {
    try {
      let created = 0;
      for (const holiday of holidays) {
        // Check if entry already exists for this date
        const existing = await db.getTimeEntriesByDate(holiday.date);
        const hasHolidayEntry = existing.some(e => e.type === 'holiday');

        if (!hasHolidayEntry) {
          const holidayEntry: TimeEntry = {
            id: generateId(),
            type: 'holiday',
            startTime: new Date(holiday.date + 'T00:00:00'),
            endTime: new Date(holiday.date + 'T08:00:00'),
            duration: 480, // 8 hours * 60 minutes
            projectId: null,
            taskId: null,
            description: `${holiday.name} (Federal Holiday)`,
            date: holiday.date,
            createdAt: new Date(),
            updatedAt: new Date(),
            isDeleted: false,
          };

          await db.addTimeEntry(holidayEntry);
          created++;
        }
      }

      setMessage(`✅ Auto-created ${created} holiday entries with 8 hours each`);
      await loadData();
    } catch (error) {
      setMessage(`❌ Error: ${error}`);
    }
  };

  // Test 4: Create a sample project
  const createSampleProject = async () => {
    try {
      const project: Project = {
        id: generateId(),
        name: 'Sample Project',
        color: '#3b82f6',
        tasks: [
          { id: generateId(), projectId: '', name: 'Development', isActive: true },
          { id: generateId(), projectId: '', name: 'Testing', isActive: true },
        ],
        isActive: true,
        createdAt: new Date(),
        updatedAt: new Date(),
      };
      project.tasks[0].projectId = project.id;
      project.tasks[1].projectId = project.id;

      await db.addProject(project);
      setMessage(`✅ Created project: ${project.name}`);
      await loadData();
    } catch (error) {
      setMessage(`❌ Error: ${error}`);
    }
  };

  // Test 5: Add a manual work entry
  const addWorkEntry = async () => {
    try {
      const today = formatDateToString(new Date());
      const entry: TimeEntry = {
        id: generateId(),
        type: 'manual',
        startTime: new Date(today + 'T09:00:00'),
        endTime: new Date(today + 'T17:00:00'),
        duration: 480, // 8 hours
        projectId: projects[0]?.id || null,
        taskId: null,
        description: 'Manual work entry - testing',
        date: today,
        createdAt: new Date(),
        updatedAt: new Date(),
        isDeleted: false,
      };

      await db.addTimeEntry(entry);
      setMessage(`✅ Added work entry for today (8 hours)`);
      await loadData();
    } catch (error) {
      setMessage(`❌ Error: ${error}`);
    }
  };

  // Test 6: Generate report
  const generateTestReport = () => {
    const report = generateReport(timeEntries, projects, holidays);
    setMessage(`📊 Report Generated:
      Total Hours: ${report.totalHours.toFixed(2)}
      Billable Hours: ${report.billableHours.toFixed(2)}
      Holiday Hours: ${report.holidayHours.toFixed(2)}
      Projects: ${report.projectBreakdown.length}
      Days: ${report.dailyBreakdown.length}`);
  };

  // Test 7: Clear all data
  const clearAllData = async () => {
    if (confirm('Clear all data from database?')) {
      await db.clearAllData();
      setMessage('🗑️ All data cleared');
      setTimeEntries([]);
      setProjects([]);
      setHolidays([]);
    }
  };

  return (
    <div className="min-h-screen bg-gray-100 p-8">
      <div className="max-w-6xl mx-auto">
        <h1 className="text-4xl font-bold text-gray-900 mb-2">
          Work Hours Tracker - Demo & Testing
        </h1>
        <p className="text-gray-600 mb-8">
          Test the core functionality: Federal holidays, database operations, and automatic 8-hour credits
        </p>

        {/* Status Message */}
        <div className="bg-blue-50 border-l-4 border-blue-500 p-4 mb-6">
          <p className="text-sm text-blue-800 whitespace-pre-line">{message}</p>
        </div>

        {/* Test Controls */}
        <div className="bg-white rounded-lg shadow p-6 mb-6">
          <h2 className="text-2xl font-semibold mb-4">Test Controls</h2>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div className="space-y-3">
              <h3 className="font-semibold text-gray-700">Holiday Tests</h3>

              <div className="flex gap-2 items-center">
                <input
                  type="number"
                  value={year}
                  onChange={(e) => setYear(parseInt(e.target.value))}
                  className="border rounded px-3 py-2 w-24"
                />
                <button
                  onClick={calculateHolidays}
                  className="bg-blue-600 text-white px-4 py-2 rounded hover:bg-blue-700"
                >
                  Calculate Holidays
                </button>
              </div>

              <button
                onClick={saveHolidaysToDb}
                className="w-full bg-green-600 text-white px-4 py-2 rounded hover:bg-green-700"
                disabled={holidays.length === 0}
              >
                Save Holidays to DB
              </button>

              <button
                onClick={autoCreateHolidayEntries}
                className="w-full bg-purple-600 text-white px-4 py-2 rounded hover:bg-purple-700 font-semibold"
                disabled={holidays.length === 0}
              >
                ⭐ Auto-Create 8hr Entries
              </button>
            </div>

            <div className="space-y-3">
              <h3 className="font-semibold text-gray-700">Data Tests</h3>

              <button
                onClick={createSampleProject}
                className="w-full bg-indigo-600 text-white px-4 py-2 rounded hover:bg-indigo-700"
              >
                Create Sample Project
              </button>

              <button
                onClick={addWorkEntry}
                className="w-full bg-teal-600 text-white px-4 py-2 rounded hover:bg-teal-700"
              >
                Add Today's Work Entry
              </button>

              <button
                onClick={generateTestReport}
                className="w-full bg-yellow-600 text-white px-4 py-2 rounded hover:bg-yellow-700"
              >
                Generate Report
              </button>

              <button
                onClick={clearAllData}
                className="w-full bg-red-600 text-white px-4 py-2 rounded hover:bg-red-700"
              >
                Clear All Data
              </button>
            </div>
          </div>
        </div>

        {/* Display Panels */}
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          {/* Holidays Panel */}
          <div className="bg-white rounded-lg shadow p-6">
            <h2 className="text-xl font-semibold mb-4">
              Federal Holidays ({holidays.length})
            </h2>
            <div className="space-y-2 max-h-96 overflow-y-auto">
              {holidays.length === 0 ? (
                <p className="text-gray-500 italic">No holidays calculated yet</p>
              ) : (
                holidays.map((holiday) => (
                  <div
                    key={holiday.id}
                    className="border-l-4 border-blue-500 bg-blue-50 p-3 rounded"
                  >
                    <div className="font-semibold text-gray-900">{holiday.name}</div>
                    <div className="text-sm text-gray-600">{holiday.date}</div>
                  </div>
                ))
              )}
            </div>
          </div>

          {/* Time Entries Panel */}
          <div className="bg-white rounded-lg shadow p-6">
            <h2 className="text-xl font-semibold mb-4">
              Time Entries ({timeEntries.length})
            </h2>
            <div className="space-y-2 max-h-96 overflow-y-auto">
              {timeEntries.length === 0 ? (
                <p className="text-gray-500 italic">No time entries yet</p>
              ) : (
                timeEntries.map((entry) => (
                  <div
                    key={entry.id}
                    className={`border-l-4 p-3 rounded ${
                      entry.type === 'holiday'
                        ? 'border-green-500 bg-green-50'
                        : 'border-gray-400 bg-gray-50'
                    }`}
                  >
                    <div className="flex justify-between">
                      <span className="font-semibold text-gray-900">
                        {entry.description}
                      </span>
                      <span className="text-sm font-mono text-gray-600">
                        {(entry.duration / 60).toFixed(1)}h
                      </span>
                    </div>
                    <div className="text-sm text-gray-600">
                      {entry.date} • {entry.type}
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>

          {/* Projects Panel */}
          <div className="bg-white rounded-lg shadow p-6">
            <h2 className="text-xl font-semibold mb-4">
              Projects ({projects.length})
            </h2>
            <div className="space-y-2 max-h-96 overflow-y-auto">
              {projects.length === 0 ? (
                <p className="text-gray-500 italic">No projects yet</p>
              ) : (
                projects.map((project) => (
                  <div key={project.id} className="border rounded p-3">
                    <div className="flex items-center gap-2">
                      <div
                        className="w-4 h-4 rounded"
                        style={{ backgroundColor: project.color }}
                      />
                      <span className="font-semibold text-gray-900">
                        {project.name}
                      </span>
                    </div>
                    <div className="text-sm text-gray-600 mt-1">
                      {project.tasks.length} tasks
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>

          {/* Statistics Panel */}
          <div className="bg-white rounded-lg shadow p-6">
            <h2 className="text-xl font-semibold mb-4">Statistics</h2>
            <div className="space-y-3">
              <div className="flex justify-between border-b pb-2">
                <span className="text-gray-600">Total Time Entries:</span>
                <span className="font-semibold">{timeEntries.length}</span>
              </div>
              <div className="flex justify-between border-b pb-2">
                <span className="text-gray-600">Holiday Entries:</span>
                <span className="font-semibold">
                  {timeEntries.filter((e) => e.type === 'holiday').length}
                </span>
              </div>
              <div className="flex justify-between border-b pb-2">
                <span className="text-gray-600">Work Entries:</span>
                <span className="font-semibold">
                  {timeEntries.filter((e) => e.type !== 'holiday').length}
                </span>
              </div>
              <div className="flex justify-between border-b pb-2">
                <span className="text-gray-600">Total Hours:</span>
                <span className="font-semibold">
                  {(timeEntries.reduce((sum, e) => sum + e.duration, 0) / 60).toFixed(1)}h
                </span>
              </div>
              <div className="flex justify-between border-b pb-2">
                <span className="text-gray-600">Holiday Hours:</span>
                <span className="font-semibold text-green-600">
                  {(timeEntries
                    .filter((e) => e.type === 'holiday')
                    .reduce((sum, e) => sum + e.duration, 0) / 60).toFixed(1)}h
                </span>
              </div>
              <div className="flex justify-between">
                <span className="text-gray-600">Projects:</span>
                <span className="font-semibold">{projects.length}</span>
              </div>
            </div>
          </div>
        </div>

        {/* Instructions */}
        <div className="bg-yellow-50 border-l-4 border-yellow-500 p-6 mt-6">
          <h3 className="font-semibold text-yellow-900 mb-2">How to Test:</h3>
          <ol className="list-decimal list-inside space-y-1 text-yellow-800">
            <li>Click "Calculate Holidays" to see all 2024 US federal holidays</li>
            <li>Click "Save Holidays to DB" to store them in IndexedDB</li>
            <li>Click "⭐ Auto-Create 8hr Entries" to automatically add 8-hour time entries for each holiday</li>
            <li>Click "Create Sample Project" to add a test project</li>
            <li>Click "Add Today's Work Entry" to add a manual work entry</li>
            <li>Click "Generate Report" to see aggregated statistics</li>
            <li>Watch the panels update in real-time!</li>
          </ol>
        </div>
      </div>
    </div>
  );
}

export default Demo;
