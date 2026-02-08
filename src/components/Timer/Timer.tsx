import { useState } from 'react';
import { useTimer } from '../../hooks/useTimer';
import { useProjects } from '../../hooks/useProjects';
import TimerDisplay from './TimerDisplay';
import TimerControls from './TimerControls';

function Timer() {
  const timer = useTimer();
  const { projects, getActiveProjects } = useProjects();
  const [selectedProjectId, setSelectedProjectId] = useState<string | null>(null);
  const [selectedTaskId, setSelectedTaskId] = useState<string | null>(null);
  const [description, setDescription] = useState('');

  const activeProjects = getActiveProjects();
  const selectedProject = activeProjects.find((p) => p.id === selectedProjectId);

  const handleStart = () => {
    timer.start(selectedProjectId, selectedTaskId, description);
  };

  const handleStop = async () => {
    console.log('Stop button clicked');
    try {
      const result = await timer.stop();
      console.log('Stop result:', result);
      if (result.success) {
        // Reset form
        setDescription('');
        alert('Time entry saved successfully!');
      } else {
        alert('Error: ' + result.error);
      }
    } catch (error) {
      console.error('Error stopping timer:', error);
      alert('Failed to stop timer: ' + error);
    }
  };

  const handleProjectChange = (projectId: string) => {
    setSelectedProjectId(projectId);
    setSelectedTaskId(null); // Reset task when project changes
    if (timer.isRunning) {
      timer.updateProject(projectId, null);
    }
  };

  const handleTaskChange = (taskId: string) => {
    setSelectedTaskId(taskId);
    if (timer.isRunning) {
      timer.updateProject(selectedProjectId, taskId);
    }
  };

  const handleDescriptionChange = (desc: string) => {
    setDescription(desc);
    if (timer.isRunning) {
      timer.updateDescription(desc);
    }
  };

  return (
    <div className="bg-white rounded-lg shadow-lg p-6">
      <h2 className="text-2xl font-bold text-gray-900 mb-6">Timer</h2>

      {/* Timer Display */}
      <TimerDisplay
        elapsedSeconds={timer.elapsedSeconds}
        isRunning={timer.isRunning}
      />

      {/* Project Selection */}
      <div className="mb-4">
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Project (Optional)
        </label>
        <select
          value={timer.isRunning ? timer.currentProjectId || '' : selectedProjectId || ''}
          onChange={(e) => handleProjectChange(e.target.value)}
          disabled={timer.isRunning}
          className="w-full border border-gray-300 rounded-lg px-4 py-2 focus:ring-2 focus:ring-blue-500 focus:border-transparent disabled:bg-gray-100"
        >
          <option value="">No Project</option>
          {activeProjects.map((project) => (
            <option key={project.id} value={project.id}>
              {project.name}
            </option>
          ))}
        </select>
      </div>

      {/* Task Selection */}
      {selectedProject && selectedProject.tasks.length > 0 && (
        <div className="mb-4">
          <label className="block text-sm font-medium text-gray-700 mb-2">
            Task (Optional)
          </label>
          <select
            value={timer.isRunning ? timer.currentTaskId || '' : selectedTaskId || ''}
            onChange={(e) => handleTaskChange(e.target.value)}
            disabled={timer.isRunning}
            className="w-full border border-gray-300 rounded-lg px-4 py-2 focus:ring-2 focus:ring-blue-500 focus:border-transparent disabled:bg-gray-100"
          >
            <option value="">No Task</option>
            {selectedProject.tasks
              .filter((t) => t.isActive)
              .map((task) => (
                <option key={task.id} value={task.id}>
                  {task.name}
                </option>
              ))}
          </select>
        </div>
      )}

      {/* Description */}
      <div className="mb-6">
        <label className="block text-sm font-medium text-gray-700 mb-2">
          Description (Optional)
        </label>
        <input
          type="text"
          value={timer.isRunning ? timer.description : description}
          onChange={(e) => handleDescriptionChange(e.target.value)}
          placeholder="What are you working on?"
          className="w-full border border-gray-300 rounded-lg px-4 py-2 focus:ring-2 focus:ring-blue-500 focus:border-transparent"
        />
      </div>

      {/* Timer Controls */}
      <TimerControls
        isRunning={timer.isRunning}
        onStart={handleStart}
        onStop={handleStop}
        onPause={timer.pause}
        onResume={timer.resume}
        onReset={timer.reset}
      />
    </div>
  );
}

export default Timer;
