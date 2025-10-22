# Memory Storage Application

A Python-based multidimensional array system for storing, organizing, and retrieving human memories.

## Overview

This application provides a structured way to store personal memories using a multidimensional array architecture. Memories are organized by category, year, month, and day, making it easy to retrieve and search through your collected experiences.

## Features

### Core Functionality
- **Multidimensional Storage**: Memories organized in a 4D structure: `Category → Year → Month → Day → Memories`
- **Rich Memory Attributes**: Each memory includes:
  - Content description
  - Category (Career, Personal, Education, etc.)
  - Timestamp
  - Tags for easy categorization
  - Emotional context
  - Location
  - Associated people
  - Importance rating (1-5)

### Operations
- Add new memories with full attribute support
- Retrieve memories by:
  - Category
  - Date (year, month, day)
  - Tags
  - Keywords (content, tags, people, location)
  - Importance level
- Search across multiple fields simultaneously
- Delete specific memories
- Export/import to JSON format
- Get detailed statistics about stored memories

## Installation

No external dependencies required! Uses only Python standard library.

```bash
python memory_storage.py
```

## Usage Examples

### Basic Usage

```python
from memory_storage import MemoryStorage
from datetime import datetime

# Create storage instance
storage = MemoryStorage()

# Add a memory
storage.create_and_add_memory(
    content="Completed my first marathon",
    category="Personal",
    tags=["achievement", "running", "health"],
    emotional_context="exhausted but proud",
    location="Boston",
    importance=5,
    timestamp=datetime(2024, 4, 15, 14, 30)
)
```

### Retrieving Memories

```python
# Get all memories from a category
career_memories = storage.get_memories_by_category("Career")

# Get memories from a specific year
memories_2024 = storage.get_memories_by_date(year=2024)

# Get memories from a specific month
march_memories = storage.get_memories_by_date(year=2024, month=3)

# Find memories by tag
travel_memories = storage.get_memories_by_tag("travel")

# Search by keyword
python_memories = storage.search_memories("python")

# Get high-importance memories
important = storage.get_memories_by_importance(min_importance=4)

# Get all memories
all_memories = storage.get_all_memories()
```

### Data Management

```python
# Export to JSON
storage.export_to_json("my_memories.json")

# Import from JSON
count = storage.import_from_json("my_memories.json")
print(f"Imported {count} memories")

# Get statistics
stats = storage.get_statistics()
print(f"Total memories: {stats['total_memories']}")
print(f"Categories: {stats['categories']}")
print(f"Date range: {stats['date_range']}")

# Delete a specific memory
storage.delete_memory(memory_id="20240415143000-1234")

# Clear all memories
storage.clear_all()
```

## Data Structure

### Memory Object
Each memory contains:
- `id`: Unique identifier (auto-generated)
- `content`: The memory description
- `category`: Organizational category
- `timestamp`: When the memory occurred
- `tags`: List of tags for categorization
- `emotional_context`: How you felt during the memory
- `location`: Where the memory took place
- `people`: Who was involved
- `importance`: Rating from 1-5

### Storage Architecture
```
storage/
├── Category 1/
│   ├── Year 1/
│   │   ├── Month 1/
│   │   │   ├── Day 1/
│   │   │   │   └── [Memory 1, Memory 2, ...]
│   │   │   └── Day 2/
│   │   └── Month 2/
│   └── Year 2/
└── Category 2/
```

## Example Output

```
============================================================
Memory Storage Application
============================================================

Adding sample memories...
✓ Added 5 memories

------------------------------------------------------------
STATISTICS
------------------------------------------------------------
Total memories: 5
Categories: Personal, Education, Career
Category breakdown:
  - Personal: 2
  - Education: 2
  - Career: 1

------------------------------------------------------------
CAREER MEMORIES
------------------------------------------------------------
  [2020-03-15 09:00] Career: Started my first programming job at Tech Corp

------------------------------------------------------------
MEMORIES TAGGED 'PROGRAMMING'
------------------------------------------------------------
  [2020-03-15 09:00] Career: Started my first programming job at Tech Corp
  [2018-09-01 16:00] Education: Learned Python programming for the first time
```

## Use Cases

- **Personal Journal**: Keep track of life experiences and milestones
- **Career Tracking**: Document professional achievements and learning
- **Travel Log**: Record adventures and trips with locations and companions
- **Learning History**: Track educational progress and new skills
- **Family History**: Preserve family memories with context and people involved

## File Structure

```
.
├── memory_storage.py      # Main application code
├── README.md             # This documentation
└── memories_export.json  # Example exported data (created after running demo)
```

## Technical Details

- **Language**: Python 3.6+
- **Dependencies**: None (uses standard library only)
- **Storage**: In-memory dictionary-based multidimensional array
- **Persistence**: JSON export/import functionality

## API Reference

### Memory Class
- `Memory(content, category, **kwargs)`: Create a new memory
- `to_dict()`: Convert to dictionary format
- `from_dict(data)`: Create from dictionary

### MemoryStorage Class
- `add_memory(memory)`: Add a Memory object
- `create_and_add_memory(content, category, **kwargs)`: Create and add in one step
- `get_memories_by_category(category)`: Filter by category
- `get_memories_by_date(year, month, day)`: Filter by date
- `get_memories_by_tag(tag)`: Filter by tag
- `search_memories(keyword, **options)`: Search across fields
- `get_memories_by_importance(min_importance)`: Filter by importance
- `get_all_memories()`: Retrieve all memories
- `get_statistics()`: Get storage statistics
- `export_to_json(filepath)`: Export to JSON file
- `import_from_json(filepath)`: Import from JSON file
- `delete_memory(memory_id)`: Delete specific memory
- `clear_all()`: Clear all storage

## License

Open source - feel free to use and modify as needed.

## Future Enhancements

Potential features for future versions:
- Database backend (SQLite, PostgreSQL)
- Web interface
- Image attachments
- Advanced filtering and sorting
- Memory linking and relationships
- Data visualization (timeline, charts)
- Encryption for sensitive memories
- Cloud synchronization
