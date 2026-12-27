const fs = require('fs');
const mongoose = require('mongoose');

async function connectDB() {
  const uri = process.env.MONGODB_URI || 'mongodb://127.0.0.1:27017/local_transit_db';
  mongoose.set('strictQuery', true);
  try {
    await mongoose.connect(uri, {
      serverSelectionTimeoutMS: 8000,
    });
    console.log(`MongoDB connected: ${mongoose.connection.host}/${mongoose.connection.name}`);
  } catch (err) {
    console.error('Failed to connect to MongoDB:', err.message);
    console.error(
      'Make sure MongoDB is running locally or MONGODB_URI in backend/.env points to a valid MongoDB Atlas cluster.'
    );
    throw err;
  }
}

module.exports = connectDB;
