The PNG files in assets are the already-generated runtime files. GIF is preview only.
To regenerate from source on Linux: copy both Python files to a scratch directory, install Python with Pillow/NumPy/SciPy and Inkscape CLI. Run the scripts from their source root; they write assets under pack/. Generation and independent decoding do not touch the Godot project.
