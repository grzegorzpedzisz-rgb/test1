"""
Memory Storage Application
A multidimensional array-based system for storing and organizing human memories.
"""

from datetime import datetime
from typing import List, Dict, Optional, Any
import json


class Memory:
    """Represents a single memory with its attributes."""

    def __init__(
        self,
        content: str,
        category: str,
        timestamp: Optional[datetime] = None,
        tags: Optional[List[str]] = None,
        emotional_context: Optional[str] = None,
        location: Optional[str] = None,
        people: Optional[List[str]] = None,
        importance: int = 3
    ):
        self.content = content
        self.category = category
        self.timestamp = timestamp or datetime.now()
        self.tags = tags or []
        self.emotional_context = emotional_context
        self.location = location
        self.people = people or []
        self.importance = importance  # 1-5 scale
        self.id = f"{self.timestamp.strftime('%Y%m%d%H%M%S')}-{hash(content) % 10000}"

    def to_dict(self) -> Dict[str, Any]:
        """Convert memory to dictionary format."""
        return {
            'id': self.id,
            'content': self.content,
            'category': self.category,
            'timestamp': self.timestamp.isoformat(),
            'tags': self.tags,
            'emotional_context': self.emotional_context,
            'location': self.location,
            'people': self.people,
            'importance': self.importance
        }

    @classmethod
    def from_dict(cls, data: Dict[str, Any]) -> 'Memory':
        """Create memory from dictionary format."""
        memory = cls(
            content=data['content'],
            category=data['category'],
            timestamp=datetime.fromisoformat(data['timestamp']),
            tags=data.get('tags', []),
            emotional_context=data.get('emotional_context'),
            location=data.get('location'),
            people=data.get('people', []),
            importance=data.get('importance', 3)
        )
        memory.id = data.get('id', memory.id)
        return memory

    def __str__(self) -> str:
        return f"[{self.timestamp.strftime('%Y-%m-%d %H:%M')}] {self.category}: {self.content}"


class MemoryStorage:
    """
    Multidimensional memory storage system.

    Structure: storage[category][year][month][day] = [Memory objects]
    """

    def __init__(self):
        self.storage: Dict[str, Dict[int, Dict[int, Dict[int, List[Memory]]]]] = {}
        self.categories = set()
        self.all_tags = set()

    def add_memory(self, memory: Memory) -> str:
        """Add a new memory to the storage system."""
        category = memory.category
        year = memory.timestamp.year
        month = memory.timestamp.month
        day = memory.timestamp.day

        # Initialize nested structure if needed
        if category not in self.storage:
            self.storage[category] = {}
        if year not in self.storage[category]:
            self.storage[category][year] = {}
        if month not in self.storage[category][year]:
            self.storage[category][year][month] = {}
        if day not in self.storage[category][year][month]:
            self.storage[category][year][month][day] = []

        # Add memory
        self.storage[category][year][month][day].append(memory)

        # Update indices
        self.categories.add(category)
        self.all_tags.update(memory.tags)

        return memory.id

    def create_and_add_memory(
        self,
        content: str,
        category: str,
        **kwargs
    ) -> str:
        """Create and add a new memory in one step."""
        memory = Memory(content=content, category=category, **kwargs)
        return self.add_memory(memory)

    def get_memories_by_category(self, category: str) -> List[Memory]:
        """Retrieve all memories from a specific category."""
        if category not in self.storage:
            return []

        memories = []
        for year_data in self.storage[category].values():
            for month_data in year_data.values():
                for day_data in month_data.values():
                    memories.extend(day_data)

        return sorted(memories, key=lambda m: m.timestamp, reverse=True)

    def get_memories_by_date(
        self,
        year: Optional[int] = None,
        month: Optional[int] = None,
        day: Optional[int] = None
    ) -> List[Memory]:
        """Retrieve memories by date criteria."""
        memories = []

        for category_data in self.storage.values():
            for y, year_data in category_data.items():
                if year and y != year:
                    continue

                for m, month_data in year_data.items():
                    if month and m != month:
                        continue

                    for d, day_data in month_data.items():
                        if day and d != day:
                            continue

                        memories.extend(day_data)

        return sorted(memories, key=lambda m: m.timestamp, reverse=True)

    def get_memories_by_tag(self, tag: str) -> List[Memory]:
        """Retrieve all memories with a specific tag."""
        memories = []

        for category_data in self.storage.values():
            for year_data in category_data.values():
                for month_data in year_data.values():
                    for day_data in month_data.values():
                        for memory in day_data:
                            if tag in memory.tags:
                                memories.append(memory)

        return sorted(memories, key=lambda m: m.timestamp, reverse=True)

    def search_memories(
        self,
        keyword: str,
        in_content: bool = True,
        in_tags: bool = True,
        in_people: bool = True,
        in_location: bool = True
    ) -> List[Memory]:
        """Search memories by keyword across various fields."""
        keyword_lower = keyword.lower()
        memories = []

        for category_data in self.storage.values():
            for year_data in category_data.values():
                for month_data in year_data.values():
                    for day_data in month_data.values():
                        for memory in day_data:
                            match = False

                            if in_content and keyword_lower in memory.content.lower():
                                match = True
                            if in_tags and any(keyword_lower in tag.lower() for tag in memory.tags):
                                match = True
                            if in_people and any(keyword_lower in person.lower() for person in memory.people):
                                match = True
                            if in_location and memory.location and keyword_lower in memory.location.lower():
                                match = True

                            if match:
                                memories.append(memory)

        return sorted(memories, key=lambda m: m.timestamp, reverse=True)

    def get_memories_by_importance(self, min_importance: int = 4) -> List[Memory]:
        """Retrieve memories with importance level >= min_importance."""
        memories = []

        for category_data in self.storage.values():
            for year_data in category_data.values():
                for month_data in year_data.values():
                    for day_data in month_data.values():
                        for memory in day_data:
                            if memory.importance >= min_importance:
                                memories.append(memory)

        return sorted(memories, key=lambda m: m.importance, reverse=True)

    def get_all_memories(self) -> List[Memory]:
        """Retrieve all stored memories."""
        memories = []

        for category_data in self.storage.values():
            for year_data in category_data.values():
                for month_data in year_data.values():
                    for day_data in month_data.values():
                        memories.extend(day_data)

        return sorted(memories, key=lambda m: m.timestamp, reverse=True)

    def get_statistics(self) -> Dict[str, Any]:
        """Get statistics about stored memories."""
        all_memories = self.get_all_memories()

        stats = {
            'total_memories': len(all_memories),
            'categories': list(self.categories),
            'category_counts': {},
            'tags': list(self.all_tags),
            'date_range': None,
            'importance_distribution': {i: 0 for i in range(1, 6)}
        }

        if all_memories:
            # Category counts
            for category in self.categories:
                stats['category_counts'][category] = len(self.get_memories_by_category(category))

            # Date range
            oldest = min(all_memories, key=lambda m: m.timestamp)
            newest = max(all_memories, key=lambda m: m.timestamp)
            stats['date_range'] = {
                'oldest': oldest.timestamp.isoformat(),
                'newest': newest.timestamp.isoformat()
            }

            # Importance distribution
            for memory in all_memories:
                stats['importance_distribution'][memory.importance] += 1

        return stats

    def export_to_json(self, filepath: str) -> None:
        """Export all memories to a JSON file."""
        all_memories = self.get_all_memories()
        data = {
            'memories': [memory.to_dict() for memory in all_memories],
            'exported_at': datetime.now().isoformat()
        }

        with open(filepath, 'w', encoding='utf-8') as f:
            json.dump(data, f, indent=2, ensure_ascii=False)

    def import_from_json(self, filepath: str) -> int:
        """Import memories from a JSON file. Returns count of imported memories."""
        with open(filepath, 'r', encoding='utf-8') as f:
            data = json.load(f)

        count = 0
        for memory_data in data.get('memories', []):
            memory = Memory.from_dict(memory_data)
            self.add_memory(memory)
            count += 1

        return count

    def delete_memory(self, memory_id: str) -> bool:
        """Delete a memory by its ID. Returns True if found and deleted."""
        for category_data in self.storage.values():
            for year_data in category_data.values():
                for month_data in year_data.values():
                    for day_data in month_data.values():
                        for i, memory in enumerate(day_data):
                            if memory.id == memory_id:
                                del day_data[i]
                                return True
        return False

    def clear_all(self) -> None:
        """Clear all stored memories."""
        self.storage.clear()
        self.categories.clear()
        self.all_tags.clear()


def main():
    """Example usage of the Memory Storage application."""
    print("=" * 60)
    print("Memory Storage Application")
    print("=" * 60)
    print()

    # Create storage instance
    storage = MemoryStorage()

    # Add sample memories
    print("Adding sample memories...")
    storage.create_and_add_memory(
        content="Started my first programming job at Tech Corp",
        category="Career",
        tags=["milestone", "programming", "career"],
        emotional_context="excited and nervous",
        importance=5,
        timestamp=datetime(2020, 3, 15, 9, 0)
    )

    storage.create_and_add_memory(
        content="Graduated from University with CS degree",
        category="Education",
        tags=["milestone", "education", "achievement"],
        emotional_context="proud and accomplished",
        location="Boston University",
        importance=5,
        timestamp=datetime(2019, 5, 20, 14, 0)
    )

    storage.create_and_add_memory(
        content="First hiking trip to the mountains with friends",
        category="Personal",
        tags=["outdoor", "friends", "adventure"],
        emotional_context="joyful and peaceful",
        location="Rocky Mountains",
        people=["Sarah", "Mike", "Jenny"],
        importance=4,
        timestamp=datetime(2021, 7, 4, 10, 30)
    )

    storage.create_and_add_memory(
        content="Learned Python programming for the first time",
        category="Education",
        tags=["programming", "learning", "python"],
        emotional_context="curious and challenged",
        importance=4,
        timestamp=datetime(2018, 9, 1, 16, 0)
    )

    storage.create_and_add_memory(
        content="Family vacation to Hawaii",
        category="Personal",
        tags=["family", "vacation", "travel"],
        emotional_context="relaxed and happy",
        location="Maui, Hawaii",
        people=["Mom", "Dad", "Sister"],
        importance=5,
        timestamp=datetime(2022, 12, 20, 8, 0)
    )

    print(f"✓ Added {len(storage.get_all_memories())} memories\n")

    # Display statistics
    print("-" * 60)
    print("STATISTICS")
    print("-" * 60)
    stats = storage.get_statistics()
    print(f"Total memories: {stats['total_memories']}")
    print(f"Categories: {', '.join(stats['categories'])}")
    print(f"Category breakdown:")
    for cat, count in stats['category_counts'].items():
        print(f"  - {cat}: {count}")
    print()

    # Search by category
    print("-" * 60)
    print("CAREER MEMORIES")
    print("-" * 60)
    career_memories = storage.get_memories_by_category("Career")
    for memory in career_memories:
        print(f"  {memory}")
    print()

    # Search by tag
    print("-" * 60)
    print("MEMORIES TAGGED 'PROGRAMMING'")
    print("-" * 60)
    programming_memories = storage.get_memories_by_tag("programming")
    for memory in programming_memories:
        print(f"  {memory}")
    print()

    # Search by keyword
    print("-" * 60)
    print("SEARCH RESULTS FOR 'python'")
    print("-" * 60)
    search_results = storage.search_memories("python")
    for memory in search_results:
        print(f"  {memory}")
    print()

    # High importance memories
    print("-" * 60)
    print("HIGH IMPORTANCE MEMORIES (5/5)")
    print("-" * 60)
    important = storage.get_memories_by_importance(5)
    for memory in important:
        print(f"  {memory}")
    print()

    # Export to JSON
    print("-" * 60)
    print("EXPORTING TO JSON")
    print("-" * 60)
    storage.export_to_json("memories_export.json")
    print("✓ Exported to memories_export.json\n")

    print("=" * 60)
    print("Demo completed successfully!")
    print("=" * 60)


if __name__ == "__main__":
    main()
