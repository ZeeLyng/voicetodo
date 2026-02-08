import { useState, useEffect, useRef, useCallback } from 'react';
import { TimeEntry } from '../types/timeEntry';
import { getActiveTimer, saveActiveTimer, clearActiveTimer } from '../services/storage/localStorage';
import { generateId, formatDateToString, calculateDuration } from '../utils/dateHelpers';
import * as db from '../services/storage/indexedDB';

interface TimerState {
  isRunning: boolean;
  startTime: Date | null;
  elapsedSeconds: number;
  currentProjectId: string | null;
  currentTaskId: string | null;
  description: string;
}

export function useTimer() {
  const [state, setState] = useState<TimerState>({
    isRunning: false,
    startTime: null,
    elapsedSeconds: 0,
    currentProjectId: null,
    currentTaskId: null,
    description: '',
  });

  const intervalRef = useRef<NodeJS.Timeout | null>(null);
  const broadcastChannel = useRef<BroadcastChannel | null>(null);

  // Initialize timer from localStorage on mount
  useEffect(() => {
    restoreTimerState();

    // Set up cross-tab synchronization
    if (typeof BroadcastChannel !== 'undefined') {
      broadcastChannel.current = new BroadcastChannel('timer-sync');
      broadcastChannel.current.onmessage = (event) => {
        if (event.data.type === 'timer-update') {
          setState(event.data.state);
        }
      };
    }

    return () => {
      if (intervalRef.current) {
        clearInterval(intervalRef.current);
      }
      if (broadcastChannel.current) {
        broadcastChannel.current.close();
      }
    };
  }, []);

  // Start/stop interval when running state changes
  useEffect(() => {
    if (state.isRunning && state.startTime) {
      intervalRef.current = setInterval(() => {
        const now = new Date();
        const elapsed = Math.floor((now.getTime() - state.startTime!.getTime()) / 1000);
        setState((prev) => ({ ...prev, elapsedSeconds: elapsed }));
      }, 1000);
    } else {
      if (intervalRef.current) {
        clearInterval(intervalRef.current);
        intervalRef.current = null;
      }
    }

    return () => {
      if (intervalRef.current) {
        clearInterval(intervalRef.current);
      }
    };
  }, [state.isRunning, state.startTime]);

  // Save timer state to localStorage whenever it changes
  useEffect(() => {
    if (state.isRunning && state.startTime) {
      saveActiveTimer({
        isRunning: state.isRunning,
        startTime: state.startTime.toISOString(),
        elapsedSeconds: state.elapsedSeconds,
        currentProjectId: state.currentProjectId,
        currentTaskId: state.currentTaskId,
        description: state.description,
      });

      // Broadcast to other tabs
      if (broadcastChannel.current) {
        broadcastChannel.current.postMessage({
          type: 'timer-update',
          state,
        });
      }
    } else if (!state.isRunning) {
      clearActiveTimer();
    }
  }, [state]);

  const restoreTimerState = () => {
    const savedTimer = getActiveTimer();
    if (savedTimer && savedTimer.isRunning) {
      const startTime = new Date(savedTimer.startTime);
      const now = new Date();
      const elapsed = Math.floor((now.getTime() - startTime.getTime()) / 1000);

      setState({
        isRunning: true,
        startTime,
        elapsedSeconds: elapsed,
        currentProjectId: savedTimer.currentProjectId,
        currentTaskId: savedTimer.currentTaskId,
        description: savedTimer.description,
      });
    }
  };

  const start = useCallback((
    projectId: string | null = null,
    taskId: string | null = null,
    description: string = ''
  ) => {
    const now = new Date();
    setState({
      isRunning: true,
      startTime: now,
      elapsedSeconds: 0,
      currentProjectId: projectId,
      currentTaskId: taskId,
      description,
    });
  }, []);

  const stop = useCallback(async (): Promise<{ success: boolean; entry?: TimeEntry; error?: string }> => {
    if (!state.startTime) {
      return { success: false, error: 'No timer is running' };
    }

    try {
      const endTime = new Date();
      const duration = calculateDuration(state.startTime, endTime);

      // Validate duration (must be > 0)
      if (duration <= 0) {
        return { success: false, error: 'Invalid duration' };
      }

      const entry: TimeEntry = {
        id: generateId(),
        type: 'timer',
        startTime: state.startTime,
        endTime,
        duration,
        projectId: state.currentProjectId,
        taskId: state.currentTaskId,
        description: state.description || 'Timed work session',
        date: formatDateToString(state.startTime),
        createdAt: new Date(),
        updatedAt: new Date(),
        isDeleted: false,
      };

      await db.addTimeEntry(entry);

      // Clear timer state
      setState({
        isRunning: false,
        startTime: null,
        elapsedSeconds: 0,
        currentProjectId: null,
        currentTaskId: null,
        description: '',
      });

      clearActiveTimer();

      return { success: true, entry };
    } catch (error) {
      console.error('Error stopping timer:', error);
      return { success: false, error: 'Failed to save time entry' };
    }
  }, [state]);

  const pause = useCallback(() => {
    setState((prev) => ({
      ...prev,
      isRunning: false,
    }));
  }, []);

  const resume = useCallback(() => {
    if (state.startTime) {
      setState((prev) => ({
        ...prev,
        isRunning: true,
      }));
    }
  }, [state.startTime]);

  const reset = useCallback(() => {
    setState({
      isRunning: false,
      startTime: null,
      elapsedSeconds: 0,
      currentProjectId: null,
      currentTaskId: null,
      description: '',
    });
    clearActiveTimer();
  }, []);

  const updateDescription = useCallback((description: string) => {
    setState((prev) => ({
      ...prev,
      description,
    }));
  }, []);

  const updateProject = useCallback((projectId: string | null, taskId: string | null = null) => {
    setState((prev) => ({
      ...prev,
      currentProjectId: projectId,
      currentTaskId: taskId,
    }));
  }, []);

  return {
    isRunning: state.isRunning,
    startTime: state.startTime,
    elapsedSeconds: state.elapsedSeconds,
    currentProjectId: state.currentProjectId,
    currentTaskId: state.currentTaskId,
    description: state.description,
    start,
    stop,
    pause,
    resume,
    reset,
    updateDescription,
    updateProject,
  };
}
