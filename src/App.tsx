import { useState } from 'react'
import Demo from './Demo'
import ProductionApp from './ProductionApp'

function App() {
  const [mode, setMode] = useState<'production' | 'demo'>('production')

  return (
    <>
      {/* Mode Switcher */}
      <div className="fixed top-4 right-4 z-50">
        <div className="bg-white rounded-lg shadow-lg border-2 border-gray-200 overflow-hidden">
          <button
            onClick={() => setMode('production')}
            className={`px-4 py-2 font-medium transition-colors ${
              mode === 'production'
                ? 'bg-blue-600 text-white'
                : 'bg-white text-gray-700 hover:bg-gray-50'
            }`}
          >
            Production
          </button>
          <button
            onClick={() => setMode('demo')}
            className={`px-4 py-2 font-medium transition-colors ${
              mode === 'demo'
                ? 'bg-blue-600 text-white'
                : 'bg-white text-gray-700 hover:bg-gray-50'
            }`}
          >
            Demo
          </button>
        </div>
      </div>

      {/* Render selected mode */}
      {mode === 'production' ? <ProductionApp /> : <Demo />}
    </>
  )
}

export default App
