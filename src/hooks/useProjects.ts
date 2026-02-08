import { useState, useEffect } from 'react';
import { Project, Task } from '../types/project';
import * as db from '../services/storage/indexedDB';
import { generateId } from '../utils/dateHelpers';
import { validateProjectName, validateHexColor } from '../utils/validators';

export function useProjects() {
  const [projects, setProjects] = useState<Project[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Load all projects on mount
  useEffect(() => {
    loadProjects();
  }, []);

  const loadProjects = async () => {
    try {
      setLoading(true);
      const allProjects = await db.getAllProjects();
      setProjects(allProjects);
      setError(null);
    } catch (err) {
      setError('Failed to load projects');
      console.error('Error loading projects:', err);
    } finally {
      setLoading(false);
    }
  };

  const addProject = async (
    name: string,
    color: string
  ): Promise<{ success: boolean; error?: string; project?: Project }> => {
    try {
      // Validate project name
      const nameValidation = validateProjectName(name);
      if (!nameValidation.valid) {
        return { success: false, error: nameValidation.error };
      }

      // Validate color
      const colorValidation = validateHexColor(color);
      if (!colorValidation.valid) {
        return { success: false, error: colorValidation.error };
      }

      const now = new Date();
      const newProject: Project = {
        id: generateId(),
        name: name.trim(),
        color,
        tasks: [],
        isActive: true,
        createdAt: now,
        updatedAt: now,
      };

      await db.addProject(newProject);
      setProjects((prev) => [...prev, newProject]);

      return { success: true, project: newProject };
    } catch (err) {
      console.error('Error adding project:', err);
      return { success: false, error: 'Failed to add project' };
    }
  };

  const updateProject = async (
    id: string,
    updates: Partial<Omit<Project, 'id' | 'createdAt'>>
  ): Promise<{ success: boolean; error?: string }> => {
    try {
      const existingProject = projects.find((p) => p.id === id);
      if (!existingProject) {
        return { success: false, error: 'Project not found' };
      }

      // Validate name if it's being updated
      if (updates.name !== undefined) {
        const nameValidation = validateProjectName(updates.name);
        if (!nameValidation.valid) {
          return { success: false, error: nameValidation.error };
        }
      }

      // Validate color if it's being updated
      if (updates.color !== undefined) {
        const colorValidation = validateHexColor(updates.color);
        if (!colorValidation.valid) {
          return { success: false, error: colorValidation.error };
        }
      }

      const updatedProject: Project = {
        ...existingProject,
        ...updates,
        id, // Ensure ID doesn't change
        updatedAt: new Date(),
      };

      await db.updateProject(updatedProject);
      setProjects((prev) => prev.map((p) => (p.id === id ? updatedProject : p)));

      return { success: true };
    } catch (err) {
      console.error('Error updating project:', err);
      return { success: false, error: 'Failed to update project' };
    }
  };

  const deleteProject = async (id: string): Promise<{ success: boolean; error?: string }> => {
    try {
      // Instead of hard delete, mark as inactive to preserve historical data
      const result = await updateProject(id, { isActive: false });
      return result;
    } catch (err) {
      console.error('Error deleting project:', err);
      return { success: false, error: 'Failed to delete project' };
    }
  };

  const addTask = async (
    projectId: string,
    taskName: string
  ): Promise<{ success: boolean; error?: string; task?: Task }> => {
    try {
      const project = projects.find((p) => p.id === projectId);
      if (!project) {
        return { success: false, error: 'Project not found' };
      }

      if (!taskName || taskName.trim().length === 0) {
        return { success: false, error: 'Task name cannot be empty' };
      }

      const newTask: Task = {
        id: generateId(),
        projectId,
        name: taskName.trim(),
        isActive: true,
      };

      const updatedProject: Project = {
        ...project,
        tasks: [...project.tasks, newTask],
        updatedAt: new Date(),
      };

      await db.updateProject(updatedProject);
      setProjects((prev) => prev.map((p) => (p.id === projectId ? updatedProject : p)));

      return { success: true, task: newTask };
    } catch (err) {
      console.error('Error adding task:', err);
      return { success: false, error: 'Failed to add task' };
    }
  };

  const updateTask = async (
    projectId: string,
    taskId: string,
    updates: Partial<Omit<Task, 'id' | 'projectId'>>
  ): Promise<{ success: boolean; error?: string }> => {
    try {
      const project = projects.find((p) => p.id === projectId);
      if (!project) {
        return { success: false, error: 'Project not found' };
      }

      const taskIndex = project.tasks.findIndex((t) => t.id === taskId);
      if (taskIndex === -1) {
        return { success: false, error: 'Task not found' };
      }

      const updatedTasks = [...project.tasks];
      updatedTasks[taskIndex] = {
        ...updatedTasks[taskIndex],
        ...updates,
      };

      const updatedProject: Project = {
        ...project,
        tasks: updatedTasks,
        updatedAt: new Date(),
      };

      await db.updateProject(updatedProject);
      setProjects((prev) => prev.map((p) => (p.id === projectId ? updatedProject : p)));

      return { success: true };
    } catch (err) {
      console.error('Error updating task:', err);
      return { success: false, error: 'Failed to update task' };
    }
  };

  const deleteTask = async (
    projectId: string,
    taskId: string
  ): Promise<{ success: boolean; error?: string }> => {
    try {
      // Mark task as inactive instead of removing
      return await updateTask(projectId, taskId, { isActive: false });
    } catch (err) {
      console.error('Error deleting task:', err);
      return { success: false, error: 'Failed to delete task' };
    }
  };

  const getActiveProjects = (): Project[] => {
    return projects.filter((p) => p.isActive);
  };

  const getProjectById = (id: string): Project | undefined => {
    return projects.find((p) => p.id === id);
  };

  const getTaskById = (projectId: string, taskId: string): Task | undefined => {
    const project = projects.find((p) => p.id === projectId);
    return project?.tasks.find((t) => t.id === taskId);
  };

  return {
    projects,
    loading,
    error,
    addProject,
    updateProject,
    deleteProject,
    addTask,
    updateTask,
    deleteTask,
    getActiveProjects,
    getProjectById,
    getTaskById,
    reload: loadProjects,
  };
}
