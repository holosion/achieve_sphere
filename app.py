import streamlit as st
import sys
import time

import psutil
import streamlit as st


def parse_numbers(raw_text: str) -> list[int]:
    parts = [item.strip() for item in raw_text.split(",") if item.strip()]
    if not parts:
        raise ValueError("Please enter at least one number.")
    return [int(item) for item in parts]


def insertion_sort_with_steps(values: list[int]) -> tuple[list[int], list[str]]:
    numbers = values.copy()
    steps: list[str] = []

    for i in range(1, len(numbers)):
        key = numbers[i]
        j = i - 1
        steps.append(f"Pass {i}: key = {key}")

        while j >= 0 and numbers[j] > key:
            numbers[j + 1] = numbers[j]
            steps.append(
                f"Move {numbers[j]} to the right -> {numbers}"
            )
            j -= 1

        numbers[j + 1] = key
        steps.append(f"Insert {key} at position {j + 1} -> {numbers}")

    return numbers, steps


def estimate_algorithm_memory(values: list[int], steps: list[str]) -> int:
    total_size = sys.getsizeof(values)
    total_size += sum(sys.getsizeof(item) for item in values)
    total_size += sys.getsizeof(steps)
    total_size += sum(sys.getsizeof(step) for step in steps)
    return total_size


def format_bytes(num_bytes: int) -> str:
    units = ["B", "KB", "MB", "GB", "TB"]
    size = float(num_bytes)

    for unit in units:
        if size < 1024 or unit == units[-1]:
            return f"{size:.2f} {unit}"
        size /= 1024

    return f"{size:.2f} TB"


st.set_page_config(page_title="Insertion Sort Demo", page_icon="*")

st.title("Insertion Sort in Python using Streamlit")
st.write(
    "Enter numbers separated by commas, then click the button to sort them "
    "using the insertion sort algorithm."
)

user_input = st.text_input(
    "Numbers",
    value="9, 5, 1, 4, 3",
    help="Example: 9, 5, 1, 4, 3",
)

if st.button("Run Insertion Sort"):
    try:
        numbers = parse_numbers(user_input)
        system_memory_before = psutil.virtual_memory()

        start_time = time.perf_counter()
        sorted_numbers, steps = insertion_sort_with_steps(numbers)
        end_time = time.perf_counter()

        system_memory_after = psutil.virtual_memory()
        execution_time = end_time - start_time
        algorithm_memory = estimate_algorithm_memory(sorted_numbers, steps)

        st.subheader("Results")
        st.write(f"Original numbers: {numbers}")
        st.write(f"Sorted numbers: {sorted_numbers}")

        st.subheader("How Insertion Sort Worked")
        for step in steps:
            st.write(step)

        st.subheader("Complexity")
        st.write("Time Complexity")
        st.write("- Best case: O(n)")
        st.write("- Average case: O(n^2)")
        st.write("- Worst case: O(n^2)")
        st.write("Space Complexity")
        st.write("- O(1) extra space")

        st.subheader("Performance")
        st.write(f"Algorithm execution time: {execution_time:.8f} seconds")
        st.write(f"Estimated memory used by this algorithm run: {format_bytes(algorithm_memory)}")
        st.write(
            "Computer memory currently in use: "
            f"{format_bytes(system_memory_after.used)} "
            f"({system_memory_after.percent}% of total RAM)"
        )
        st.write(
            "Memory in use before the algorithm started: "
            f"{format_bytes(system_memory_before.used)}"
        )
        st.write(
            "Memory in use after the algorithm finished: "
            f"{format_bytes(system_memory_after.used)}"
        )

    except ValueError:
        st.error("Please enter only whole numbers separated by commas.")
