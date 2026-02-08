export interface Task {
  id: string;
  projectId: string;
  name: string;
  isActive: boolean;
}

export interface Project {
  id: string;
  name: string;
  color: string;        // Hex color for visualization
  tasks: Task[];
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}
