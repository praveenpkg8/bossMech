# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

BigBssFight is a Godot 4.5 game project. This is a minimal Godot project containing only the essential project files:

- `project.godot` - Main Godot project configuration file
- `icon.svg` - Game icon
- `icon.svg.import` - Godot import configuration for the icon

## Development Commands

### Running the Project
```bash
# Open project in Godot editor
godot --editor /path/to/project

# Run the game directly
godot /path/to/project
```

### Project Management
```bash
# Export project (requires export presets configured in Godot editor)
godot --headless --export "preset_name" output_path
```

## Architecture

This is a minimal Godot project with the following structure:
- Root project directory contains the main project.godot configuration
- Uses mobile rendering optimization (renderer/rendering_method="mobile")
- Currently configured for 4.5 engine features with mobile support

## Development Notes

- The project is currently in a minimal state with only core project files
- No source code files (.gd, .cs, etc.) are present yet
- The project uses Godot's default scene structure
- Export presets need to be configured through the Godot editor UI before exporting to different platforms

## Godot Version

This project is configured for Godot 4.5 with mobile features enabled.