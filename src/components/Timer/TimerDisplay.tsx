import { formatElapsedTime } from '../../utils/dateHelpers';

interface TimerDisplayProps {
  elapsedSeconds: number;
  isRunning: boolean;
}

function TimerDisplay({ elapsedSeconds, isRunning }: TimerDisplayProps) {
  const formattedTime = formatElapsedTime(elapsedSeconds);

  return (
    <div className="text-center mb-8">
      <div
        className={`text-6xl font-mono font-bold ${
          isRunning ? 'text-blue-600 animate-pulse' : 'text-gray-400'
        }`}
      >
        {formattedTime}
      </div>
      <div className="text-sm text-gray-500 mt-2">
        {isRunning ? (
          <span className="flex items-center justify-center gap-2">
            <span className="relative flex h-3 w-3">
              <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-red-400 opacity-75"></span>
              <span className="relative inline-flex rounded-full h-3 w-3 bg-red-500"></span>
            </span>
            Recording...
          </span>
        ) : (
          'Ready to start'
        )}
      </div>
    </div>
  );
}

export default TimerDisplay;
